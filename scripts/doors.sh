#!/usr/bin/env bash
# doors.sh — Are the server's doors closed? (chapter 2)
#
#   Read-only. It never changes anything: the changes in chapter 2 are
#   done by hand on purpose, because a mistake with SSH or the firewall
#   can lock you out of your own server.
#
#   sudo ./doors.sh            # same as --check
#
#   Guide: docs/en/02-closing-the-doors.md  ·  Guía: docs/es/02-cerrar-las-puertas.md
#   License: MIT

set -euo pipefail

# ROOT lets the tests point the file checks at a temporary folder.
ROOT="${ROOT:-}"

ok()   { printf '  \342\234\205 %s\n' "$*"; }
warn() { printf '  \360\237\237\241 %s\n' "$*"; }
bad()  { printf '  \360\237\224\264 %s\n' "$*"; }
info() { printf '  \342\200\242 %s\n' "$*"; }
title(){ printf '\n%s\n' "$*"; }

check_ssh() {
  title "SSH"
  local sshd_bin=""
  if [[ -x /usr/sbin/sshd ]]; then sshd_bin=/usr/sbin/sshd
  elif command -v sshd >/dev/null; then sshd_bin="$(command -v sshd)"
  fi
  if [[ -n "$ROOT" || -z "$sshd_bin" ]]; then
    info "sshd not found here: skipping."
    return
  fi
  if [[ $EUID -ne 0 ]]; then
    info "Run with sudo to read the SSH server's real settings."
    return
  fi
  local cfg
  cfg="$("$sshd_bin" -T 2>/dev/null || true)"
  # sshd -T prints the settings the server really uses, after reading every file.
  setting() { awk -v k="$1" '$1==k {$1=""; sub(/^ /, ""); print; exit}' <<<"$cfg"; }

  if [[ "$(setting passwordauthentication)" == "no" ]]; then
    ok "Passwords are not accepted (keys only)."
  else
    bad "Passwords are still accepted. See step 3."
  fi
  if [[ "$(setting kbdinteractiveauthentication)" == "no" ]]; then
    ok "Keyboard-interactive login is off."
  else
    warn "Keyboard-interactive login is on (another way to type a password)."
  fi
  if [[ "$(setting permitrootlogin)" == "no" ]]; then
    ok "root cannot log in over SSH."
  else
    bad "root may log in over SSH. See step 3."
  fi
  local users
  users="$(setting allowusers)"
  if [[ -n "$users" ]]; then
    ok "Only these users may log in: $users"
  else
    warn "Any user may log in (no AllowUsers)."
  fi

  local who="${SUDO_USER:-}" keys="" n=0
  [[ -n "$who" ]] && keys="$(getent passwd "$who" | cut -d: -f6)/.ssh/authorized_keys"
  if [[ -n "$keys" && -r "$keys" ]]; then
    n="$(grep -cE '^(ssh-|ecdsa-|sk-)' "$keys" || true)"
    info "$who has $n authorized key(s)."
  fi
}

check_firewall() {
  title "Firewall"
  if [[ -n "$ROOT" ]] || ! command -v ufw >/dev/null; then
    warn "ufw not installed (or not checked). See step 4."
    return
  fi
  if [[ $EUID -ne 0 ]]; then
    info "Run with sudo to read the firewall."
    return
  fi
  local st
  st="$(ufw status verbose 2>/dev/null || true)"
  if grep -q '^Status: active' <<<"$st"; then
    ok "ufw is active."
    if grep -q 'deny (incoming)' <<<"$st"; then
      ok "Incoming: denied by default."
    else
      bad "Incoming is NOT denied by default."
    fi
    if grep -qE 'ALLOW IN +Anywhere' <<<"$st"; then
      warn "Some rule allows traffic from Anywhere. Is that on purpose?"
    fi
  else
    bad "ufw is not active. See step 4."
  fi
}

check_listening() {
  title "Listening ports"
  if [[ -n "$ROOT" ]] || ! command -v ss >/dev/null; then
    info "Skipped."
    return
  fi
  # Lists what listens on every interface (0.0.0.0, [::] or *), not only on localhost.
  local open
  # High UDP ports (32768 and up) are temporary client ports: they are left out.
  open="$(ss -Htuln 2>/dev/null \
    | awk '$5 ~ /^(0\.0\.0\.0|\[::\]|\*):/ { n = split($5, p, ":"); port = p[n] + 0
            if ($1 == "udp" && port >= 32768) next; print $1 " " port }' \
    | sort -u -k2,2n -k1,1 || true)"
  if [[ -z "$open" ]]; then
    ok "Nothing listens on all interfaces."
  else
    info "Listening on all interfaces (the firewall decides who gets in):"
    printf '      %s\n' "${open//$'\n'/$'\n'      }"
  fi
}

check_updates() {
  title "Security updates"
  local f="$ROOT/etc/apt/apt.conf.d/20auto-upgrades"
  if [[ -r "$f" ]] && grep -qE 'Unattended-Upgrade "1"' "$f" \
                   && grep -qE 'Update-Package-Lists "1"' "$f"; then
    ok "Automatic security updates are on."
  else
    warn "Automatic security updates are off. See step 5."
  fi
}

check_wifi() {
  title "Wi-Fi"
  local f="$ROOT/etc/network/interfaces"
  # Never prints the value: it only says whether a Wi-Fi password is stored there.
  if [[ -r "$f" ]] && grep -qE '^\s*wpa-(psk|passphrase)\b' "$f"; then
    bad "A Wi-Fi password is stored in plain text in /etc/network/interfaces. See step 6."
  else
    ok "No Wi-Fi password in /etc/network/interfaces."
  fi
}

case "${1:---check}" in
  --check)
    echo "doors.sh --check (read-only: nothing is changed)"
    check_ssh; check_firewall; check_listening; check_updates; check_wifi
    echo ;;
  -h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
