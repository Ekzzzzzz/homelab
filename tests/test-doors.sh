#!/usr/bin/env bash
# pass() and fail() always return 0, so "test && pass || fail" is a safe if/else here.
# shellcheck disable=SC2015
# Tests for scripts/doors.sh. File checks read from a temporary ROOT.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
script="$here/scripts/doors.sh"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
fails=0
pass() { printf 'ok   %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1"; fails=$((fails + 1)); }

mkdir -p "$tmp/etc/network" "$tmp/etc/apt/apt.conf.d"

# 1. Runs and writes nothing.
before="$(find "$tmp" | wc -l)"
ROOT="$tmp" "$script" >/dev/null 2>&1 && pass "--check exits 0" || fail "--check exits 0"
[[ "$(find "$tmp" | wc -l)" == "$before" ]] && pass "--check writes nothing" || fail "--check writes nothing"

# 2. Flags a stored Wi-Fi password, without printing it.
printf 'iface wlo1 inet dhcp\n    wpa-ssid MyNet\n    wpa-psk not-a-real-secret\n' > "$tmp/etc/network/interfaces"
out="$(ROOT="$tmp" "$script" 2>&1)"
grep -q 'Wi-Fi password is stored' <<<"$out" && pass "flags wpa-psk" || fail "flags wpa-psk"
grep -q 'not-a-real-secret' <<<"$out" && fail "never prints the password" || pass "never prints the password"

# 3. Clean interfaces file is OK.
printf 'allow-hotplug eth0\niface eth0 inet dhcp\n' > "$tmp/etc/network/interfaces"
out="$(ROOT="$tmp" "$script" 2>&1)"; grep -q 'No Wi-Fi password' <<<"$out" && pass "clean file passes" || fail "clean file passes"

# 4. Automatic updates: off, then on.
out="$(ROOT="$tmp" "$script" 2>&1)"; grep -q 'updates are off' <<<"$out" && pass "detects updates off" || fail "detects updates off"
printf 'APT::Periodic::Update-Package-Lists "1";\nAPT::Periodic::Unattended-Upgrade "1";\n' \
  > "$tmp/etc/apt/apt.conf.d/20auto-upgrades"
out="$(ROOT="$tmp" "$script" 2>&1)"; grep -q 'updates are on' <<<"$out" && pass "detects updates on" || fail "detects updates on"

# 5. Unknown options fail.
if "$script" --nope >/dev/null 2>&1; then fail "unknown option fails"; else pass "unknown option fails"; fi

echo
if (( fails == 0 )); then echo "All tests passed."; else echo "$fails test(s) failed."; exit 1; fi
