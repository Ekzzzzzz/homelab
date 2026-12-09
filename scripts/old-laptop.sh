#!/usr/bin/env bash
# old-laptop.sh — Is this old laptop fit to be a 24/7 server?
#
#   Read-only by default. Nothing on the system changes unless you pass --apply.
#
#   ./old-laptop.sh                      # same as --check: read-only report
#   sudo ./old-laptop.sh --check         # with sudo it can also read the disk's SMART data
#   sudo ./old-laptop.sh --measure /dev/sda
#                                        # count disk head parks in 60 s (read-only)
#   sudo ./old-laptop.sh --apply lid     # keep running with the lid closed
#   sudo ./old-laptop.sh --apply apm /dev/disk/by-id/ata-XXXX
#                                        # stop the disk head from parking every few seconds
#
#   Every --apply shows exactly what it will write, asks before writing,
#   keeps a .bak of anything it replaces and prints how to undo it.
#
#   Guide: docs/en/01-old-laptop.md  ·  Guía: docs/es/01-laptop-vieja.md
#   License: MIT

set -euo pipefail

# ROOT lets the tests write into a temporary folder instead of /etc.
ROOT="${ROOT:-}"
# SYS_BLOCK lets the tests fake the list of disks.
SYS_BLOCK="${SYS_BLOCK:-/sys/block}"
TODAY="$(date +%Y%m%d)"

ok()   { printf '  \342\234\205 %s\n' "$*"; }   # ✅
warn() { printf '  \360\237\237\241 %s\n' "$*"; } # 🟡
bad()  { printf '  \360\237\224\264 %s\n' "$*"; } # 🔴
info() { printf '  \342\200\242 %s\n' "$*"; }      # •
title(){ printf '\n%s\n' "$*"; }

usage() {
  sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'
}

# ---------------------------------------------------------------- check ---

check_machine() {
  title "Machine"
  local model="unknown"
  [[ -r /sys/class/dmi/id/product_name ]] && model="$(cat /sys/class/dmi/id/product_name)"
  info "Model: $model"
  info "CPU: $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//')"

  # Programs built for x86-64-v2 or newer will not run on a v1 CPU.
  local level="unknown" ld
  for ld in /lib64/ld-linux-x86-64.so.2 /lib/x86_64-linux-gnu/ld-linux-x86-64.so.2; do
    if [[ -x "$ld" ]]; then
      level="$("$ld" --help 2>/dev/null | grep -E 'x86-64-v[0-9] \(supported' | head -1 | awk '{print $1}')" || true
      break
    fi
  done
  if [[ -z "$level" ]]; then
    warn "CPU level: x86-64-v1 only. Check every program/image before installing it (many need v2)."
  elif [[ "$level" == "unknown" ]]; then
    info "CPU level: could not tell (no glibc loader found)."
  else
    ok "CPU level: up to $level"
  fi

  local mem_kb
  mem_kb="$(awk '/MemTotal/ {print $2}' /proc/meminfo)"
  local mem_mb=$(( mem_kb / 1024 ))
  if (( mem_mb < 1500 )); then
    warn "RAM: ${mem_mb} MiB. Enough for DNS or file sync, not for containers."
  else
    ok "RAM: ${mem_mb} MiB"
  fi
}

check_power() {
  title "Power"
  local found=0 bat cap status
  for bat in /sys/class/power_supply/BAT*; do
    [[ -d "$bat" ]] || continue
    found=1
    cap="$(cat "$bat/capacity" 2>/dev/null || echo '?')"
    status="$(cat "$bat/status" 2>/dev/null || echo '?')"
    if [[ "$cap" == "0" && "$status" == "Not charging" ]]; then
      bad "$(basename "$bat"): ${cap}% and '${status}'. Probably dead: consider removing it (old lithium cells can swell)."
    else
      info "$(basename "$bat"): ${cap}% · ${status}"
    fi
  done
  if (( found == 0 )); then
    warn "No battery. Unplugging = instant power cut: always 'sudo poweroff' first."
  fi
}

check_lid() {
  title "Lid"
  local cfg
  if command -v systemd-analyze >/dev/null; then
    cfg="$(systemd-analyze cat-config systemd/logind.conf 2>/dev/null | grep -E '^\s*HandleLidSwitch' || true)"
  else
    cfg=""
  fi
  if grep -q 'HandleLidSwitch=ignore' <<<"$cfg" \
     && grep -q 'HandleLidSwitchExternalPower=ignore' <<<"$cfg"; then
    ok "Closing the lid does nothing (HandleLidSwitch=ignore)."
  else
    warn "Closing the lid may suspend the machine. Fix: sudo $0 --apply lid"
  fi
}

check_disks() {
  title "Disks"
  local dev name rot
  for dev in "$SYS_BLOCK"/*; do
    name="$(basename "$dev")"
    [[ "$name" =~ ^(loop|ram|zram|sr|dm-|md) ]] && continue
    [[ -r "$dev/queue/rotational" ]] || continue
    # Size 0 = nothing inside (e.g. an empty SD card reader): not a disk to check.
    [[ "$(cat "$dev/size" 2>/dev/null || echo 0)" == "0" ]] && continue
    rot="$(cat "$dev/queue/rotational")"
    if [[ "$rot" == "1" ]]; then
      info "/dev/$name: spinning disk (HDD)"
    else
      info "/dev/$name: SSD / flash"
    fi
    check_smart "/dev/$name" "$rot"
  done
}

# Reads one SMART attribute's raw value from `smartctl -A` output.
attr() { awk -v id="$1" '$1==id {print $10; exit}' <<<"$2"; }

check_smart() {
  local disk="$1" rot="$2" out health
  if ! command -v smartctl >/dev/null; then
    warn "    smartctl not installed: sudo apt install --no-install-recommends smartmontools"
    return
  fi
  if [[ $EUID -ne 0 ]]; then
    info "    Run with sudo to read SMART data."
    return
  fi
  health="$(smartctl -H "$disk" 2>/dev/null | grep -E 'overall-health|SMART Health Status' || true)"
  [[ -n "$health" ]] && info "    ${health#*: }"

  out="$(smartctl -A "$disk" 2>/dev/null || true)"
  local realloc pending offline cycles hours
  realloc="$(attr 5 "$out")"; pending="$(attr 197 "$out")"; offline="$(attr 198 "$out")"
  cycles="$(attr 193 "$out")"; hours="$(attr 9 "$out")"
  [[ -n "$hours" ]] && info "    Power-on hours: $hours"

  if [[ -n "$realloc$pending$offline" ]]; then
    if [[ "${realloc:-0}" != "0" || "${pending:-0}" != "0" || "${offline:-0}" != "0" ]]; then
      bad "    Bad sectors: reallocated=${realloc:-?} pending=${pending:-?} offline=${offline:-?}. Never the ONLY copy of anything."
    else
      ok "    Bad sectors: none (reallocated, pending and offline-uncorrectable are 0)"
    fi
  fi

  if [[ "$rot" == "1" && -n "$cycles" ]]; then
    info "    Head load cycles: $cycles (measure the rate: see the guide, step 4)"
    local apm
    apm="$(smartctl -g apm "$disk" 2>/dev/null | awk -F: '/APM/ {sub(/^ */,"",$2); print $2; exit}')"
    [[ -n "$apm" ]] && info "    APM: $apm"
  fi
}

do_check() {
  echo "old-laptop.sh --check (read-only: nothing is changed)"
  check_machine
  check_power
  check_lid
  check_disks
  echo
}

# ---------------------------------------------------------------- apply ---

confirm() {
  local answer
  read -r -p "  Write it? [y/N] " answer
  [[ "$answer" == "y" || "$answer" == "Y" ]]
}

# Shows the new file, backs up the old one (if any), then writes.
write_file() {
  local target="$1" content="$2"
  echo
  if [[ -e "$target" && "$(cat "$target")" == "$content" ]]; then
    ok "$target is already in place. Nothing to do."
    return 1
  fi
  echo "  Will write $target:"
  echo "  ----"
  printf '  | %s\n' "${content//$'\n'/$'\n'  | }"
  echo "  ----"
  [[ -e "$target" ]] && echo "  It exists: the old one will be kept as $target.bak-$TODAY"
  confirm || { echo "  Cancelled. Nothing changed."; return 1; }
  mkdir -p "$(dirname "$target")"
  [[ -e "$target" ]] && cp -a "$target" "$target.bak-$TODAY"
  printf '%s\n' "$content" > "$target"
  ok "Written."
}

need_root() {
  if [[ -z "$ROOT" && $EUID -ne 0 ]]; then
    echo "  --apply needs sudo." >&2
    exit 1
  fi
}

apply_lid() {
  need_root
  local target="$ROOT/etc/systemd/logind.conf.d/lid.conf"
  local content="# old-laptop.sh: keep running with the lid closed (it's a server now).
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore"
  write_file "$target" "$content" || return 0
  if [[ -z "$ROOT" ]]; then
    systemctl restart systemd-logind
    ok "systemd-logind restarted."
  fi
  echo
  echo "  Check:  close the lid, wait a minute, then 'ssh' in from another machine."
  echo "  Undo:   sudo rm $target && sudo systemctl restart systemd-logind"
}

apply_apm() {
  need_root
  local disk="${1:-}"
  if [[ "$disk" != /dev/disk/by-id/* ]]; then
    echo "  Give the disk by its stable name, e.g. /dev/disk/by-id/ata-MODEL_SERIAL" >&2
    echo "  (list them with: ls -l /dev/disk/by-id/ | grep -v part)" >&2
    exit 1
  fi
  if [[ -z "$ROOT" && ! -e "$disk" ]]; then
    echo "  $disk does not exist." >&2
    exit 1
  fi
  local target="$ROOT/etc/systemd/system/disk-apm.service"
  local content="# old-laptop.sh: stop the head from parking every few seconds.
# The disk forgets APM on power-off, so it is set again on every boot.
[Unit]
Description=Disk APM 254 (no aggressive head parking)

[Service]
Type=oneshot
ExecStart=/usr/sbin/smartctl -q errorsonly -s apm,254 $disk

[Install]
WantedBy=multi-user.target"
  write_file "$target" "$content" || return 0
  if [[ -z "$ROOT" ]]; then
    systemd-analyze verify "$target"
    systemctl daemon-reload
    systemctl enable --now disk-apm.service
    ok "disk-apm.service enabled and run once."
  fi
  echo
  echo "  Check:  sudo smartctl -g apm $disk   (should say 254)"
  echo "  Undo:   sudo systemctl disable --now disk-apm.service && sudo rm $target \\"
  echo "          && sudo smartctl -s apm,128 $disk"
}

# -------------------------------------------------------------- measure ---

# Counts how many times the disk head parks in 60 seconds (read-only).
do_measure() {
  local disk="${1:-}" secs="${MEASURE_SECONDS:-60}" a b
  if [[ -z "$disk" ]]; then
    echo "  Usage: sudo $0 --measure /dev/sda" >&2
    exit 1
  fi
  if ! command -v smartctl >/dev/null; then
    echo "  smartctl not installed: sudo apt install --no-install-recommends smartmontools" >&2
    exit 1
  fi
  a="$(attr 193 "$(smartctl -A "$disk" 2>/dev/null || true)")"
  if [[ -z "$a" ]]; then
    echo "  $disk does not report head load cycles (attribute 193). Nothing to measure." >&2
    exit 1
  fi
  echo "  Measuring $disk for $secs s (read-only)..."
  sleep "$secs"
  b="$(attr 193 "$(smartctl -A "$disk" 2>/dev/null || true)")"
  local n=$(( b - a ))
  echo "  Head load cycles in $secs s: $n"
  if (( n > 0 )); then
    warn "About $(( n * 86400 / (secs > 0 ? secs : 1) )) per day. Consider: sudo $0 --apply apm /dev/disk/by-id/..."
  else
    ok "The head is not parking. Nothing to fix."
  fi
}

# ----------------------------------------------------------------- main ---

case "${1:---check}" in
  --check)  do_check ;;
  --measure) do_measure "${2:-}" ;;
  --apply)
    case "${2:-}" in
      lid) apply_lid ;;
      apm) apply_apm "${3:-}" ;;
      *)   usage; exit 1 ;;
    esac ;;
  -h|--help) usage ;;
  *) usage; exit 1 ;;
esac
