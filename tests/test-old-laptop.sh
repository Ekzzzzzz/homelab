#!/usr/bin/env bash
# pass() and fail() always return 0, so "test && pass || fail" is a safe if/else here.
# shellcheck disable=SC2015
# Tests for scripts/old-laptop.sh. They never touch the real /etc:
# every --apply runs with ROOT pointing to a temporary folder.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
script="$here/scripts/old-laptop.sh"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
fails=0

pass() { printf 'ok   %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1"; fails=$((fails + 1)); }

# 1. --check runs and changes nothing.
before="$(find "$tmp" | wc -l)"
if ROOT="$tmp" "$script" --check >/dev/null 2>&1; then pass "--check exits 0"; else fail "--check exits 0"; fi
[[ "$(find "$tmp" | wc -l)" == "$before" ]] && pass "--check writes nothing" || fail "--check writes nothing"

# 2. Answering "n" writes nothing.
echo n | ROOT="$tmp" "$script" --apply lid >/dev/null
[[ ! -e "$tmp/etc/systemd/logind.conf.d/lid.conf" ]] && pass "'n' cancels" || fail "'n' cancels"

# 3. Answering "y" writes the drop-in.
echo y | ROOT="$tmp" "$script" --apply lid >/dev/null
grep -q '^HandleLidSwitch=ignore$' "$tmp/etc/systemd/logind.conf.d/lid.conf" 2>/dev/null \
  && pass "'y' writes lid.conf" || fail "'y' writes lid.conf"

# 4. Running it again is a no-op (no prompt, no .bak).
out="$(ROOT="$tmp" "$script" --apply lid </dev/null)"
grep -q 'already in place' <<<"$out" && pass "second run is a no-op" || fail "second run is a no-op"
compgen -G "$tmp/etc/systemd/logind.conf.d/lid.conf.bak-*" >/dev/null \
  && fail "no .bak when nothing changes" || pass "no .bak when nothing changes"

# 5. A different existing file is backed up before being replaced.
echo "# old content" > "$tmp/etc/systemd/logind.conf.d/lid.conf"
echo y | ROOT="$tmp" "$script" --apply lid >/dev/null
bak="$(compgen -G "$tmp/etc/systemd/logind.conf.d/lid.conf.bak-*" | head -1)"
[[ -n "$bak" ]] && grep -q 'old content' "$bak" && pass "keeps a .bak of the old file" || fail "keeps a .bak of the old file"

# 6. APM refuses unstable disk names like /dev/sda.
if ROOT="$tmp" "$script" --apply apm /dev/sda </dev/null >/dev/null 2>&1; then
  fail "apm refuses /dev/sda"
else
  pass "apm refuses /dev/sda"
fi

# 7. APM writes a unit that uses the stable name.
echo y | ROOT="$tmp" "$script" --apply apm /dev/disk/by-id/ata-TEST_DISK >/dev/null
grep -q 'apm,254 /dev/disk/by-id/ata-TEST_DISK$' "$tmp/etc/systemd/system/disk-apm.service" 2>/dev/null \
  && pass "apm unit uses the by-id name" || fail "apm unit uses the by-id name"

# 8. --measure counts cycles with a fake smartctl (never touches a real disk).
fake="$tmp/fakebin"; mkdir -p "$fake"
cat > "$fake/smartctl" <<'FAKE'
#!/usr/bin/env bash
f="${TMPDIR:-/tmp}/fake-smart-count"; n=$(cat "$f" 2>/dev/null || echo 1000); echo $((n + 6)) > "$f"
echo "193 Load_Cycle_Count 0x0032 001 001 000 Old_age Always - $n"
FAKE
chmod +x "$fake/smartctl"
out="$(TMPDIR="$tmp" PATH="$fake:$PATH" MEASURE_SECONDS=0 "$script" --measure /dev/fake 2>&1)"; rc=$?
(( rc == 0 )) && grep -q 'cycles in 0 s: 6' <<<"$out" && grep -q 'per day' <<<"$out" && pass "--measure counts the difference" || fail "--measure counts the difference"
if "$script" --measure >/dev/null 2>&1; then fail "--measure needs a disk"; else pass "--measure needs a disk"; fi

# 9. An empty card reader (size 0) is skipped; a real disk is listed.
sys="$tmp/sys"; mkdir -p "$sys/sda/queue" "$sys/sdb/queue"
echo 1 > "$sys/sda/queue/rotational"; echo 625142448 > "$sys/sda/size"
echo 1 > "$sys/sdb/queue/rotational"; echo 0 > "$sys/sdb/size"
out="$(SYS_BLOCK="$sys" "$script" --check 2>&1)"
grep -q '/dev/sda: spinning disk' <<<"$out" && ! grep -q '/dev/sdb' <<<"$out" \
  && pass "skips an empty card reader" || fail "skips an empty card reader"

# 10. Unknown options fail.
if "$script" --nope >/dev/null 2>&1; then fail "unknown option fails"; else pass "unknown option fails"; fi

echo
if (( fails == 0 )); then echo "All tests passed."; else echo "$fails test(s) failed."; exit 1; fi
