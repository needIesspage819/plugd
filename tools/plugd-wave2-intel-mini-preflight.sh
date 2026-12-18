#!/usr/bin/env bash
# Exact simulator probe, no project required. Default cleans up; --keep-booted returns the UDID.
set -euo pipefail
fail() { printf 'Intel mini preflight: %s\n' "$*" >&2; exit 2; }
case "$#:$*" in '0:'|'1:--keep-booted') ;; *) fail 'expected no argument or --keep-booted' ;; esac
[[ "$(uname -s)" == Darwin && "$(uname -m)" == x86_64 ]] || fail 'requires a native Intel Mac'
[[ "$(sysctl -in sysctl.proc_translated 2>/dev/null || true)" != 1 ]] || fail 'Rosetta is not an Intel host'
export DEVELOPER_DIR=/Applications/Xcode_26.6.app/Contents/Developer
[[ -d "$DEVELOPER_DIR" ]] || fail "missing $DEVELOPER_DIR"
toolchain="$(xcodebuild -version)"
printf 'Host: %s\n%s\n' "$(uname -m)" "$toolchain" >&2
grep -Fxq 'Xcode 26.6' <<<"$toolchain" || fail 'wrong Xcode version'
grep -Fxq 'Build version 17F113' <<<"$toolchain" || fail 'wrong Xcode build'
[[ "$(xcrun --sdk iphonesimulator --show-sdk-version)" == 26.5 ]] || fail 'missing the exact simulator SDK'

model=com.apple.CoreSimulator.SimDeviceType.iPhone-12-mini
runtime=com.apple.CoreSimulator.SimRuntime.iOS-26-5
xcrun simctl list devicetypes -j | python3 -c '
import json, sys
matches = [d for d in json.load(sys.stdin)["devicetypes"] if d.get("identifier") == sys.argv[1] and d.get("name") == "iPhone 12 mini"]
sys.exit(0 if len(matches) == 1 else "Missing exact iPhone 12 mini device type.")
' "$model"
xcrun simctl list runtimes -j | python3 -c '
import json, sys
matches = [r for r in json.load(sys.stdin)["runtimes"] if r.get("identifier") == sys.argv[1] and r.get("version") in ("26.5", "26.5.0") and r.get("buildversion") == "23F77" and r.get("isAvailable") is True]
sys.exit(0 if len(matches) == 1 else "Missing or unavailable exact iOS 26.5 (23F77) runtime; no automatic download or substitute.")
' "$runtime"

tmp="$(mktemp -d)"
dev=''
cleanup() {
    if [[ -n "$dev" ]]; then
        xcrun simctl shutdown "$dev" >/dev/null 2>&1 || true
        xcrun simctl delete "$dev" >/dev/null 2>&1 || true
    fi
    rm -f "$tmp/boot.png"
    rmdir "$tmp" || true
}
trap cleanup EXIT
dev="$(xcrun simctl create 'Plugd Intel QA iPhone 12 mini' "$model" "$runtime")"
[[ -n "$dev" ]] || fail 'simctl did not return a device UDID'
xcrun simctl boot "$dev" >&2
python3 - "$dev" <<'BOOT' >&2
import subprocess, sys
subprocess.run(["xcrun", "simctl", "bootstatus", sys.argv[1], "-b"], timeout=180, check=True)
BOOT
xcrun simctl list devices -j | python3 -c '
import json, sys
runtime, model, udid = sys.argv[1:]
matches = [d for d in json.load(sys.stdin)["devices"].get(runtime, []) if d.get("udid") == udid and d.get("deviceTypeIdentifier") == model and d.get("state") == "Booted"]
sys.exit(0 if len(matches) == 1 else "Exact runtime/model was not reported Booted.")
' "$runtime" "$model" "$dev"
xcrun simctl io "$dev" screenshot "$tmp/boot.png" >&2
python3 - "$tmp/boot.png" <<'PNG'
import struct, sys
with open(sys.argv[1], "rb") as file:
    h = file.read(24)
if len(h) != 24 or h[:8] != b"\x89PNG\r\n\x1a\n" or h[12:16] != b"IHDR" or struct.unpack(">II", h[16:24]) != (1080, 2340):
    sys.exit("Unexpected simulator screenshot; no fake device/size fallback.")
PNG
printf 'Verified: Intel x86_64, Xcode 26.6 (17F113), iPhone 12 mini, iOS 26.5 (23F77), booted, 1080x2340.\n' >&2
if [[ "$#" == 1 ]]; then
    printf '%s\n' "$dev"
    dev=''  # Transfer cleanup of this device to the fixture caller.
fi
