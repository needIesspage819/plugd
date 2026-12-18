#!/usr/bin/env bash
# Run from a clean, detached worktree on an authorized Mac. No release or network operations.
set -euo pipefail
fail() { printf '18 Pro simulator QA: %s\n' "$*" >&2; exit 2; }
here="$(cd "$(dirname "$0")" && pwd)"
product=38cb40ee60d32803c46219696f9db43b629071da
tree=04b6981390cb2f856f8ef6d0478c396db395cd7a
model=com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro
runtime=com.apple.CoreSimulator.SimRuntime.iOS-27-2
runtime_build=24B8117
app_id=com.plugd.app
out="${1:-}"
scene="${2:-all}"
start="${3:-0}"; stop="${4:-89}"
case "$scene" in all|preview-home|preview-lock|charging) ;; *) fail "unknown scene";; esac
python3 - "$start" "$stop" "$scene" <<'CHECK'
import sys
a,b=map(int,sys.argv[1:3]); assert 0<=a<b<=89
assert sys.argv[3]!="all" or (a,b)==(0,89)
CHECK
case "$out" in /*) ;; *) fail 'pass a fresh absolute evidence directory outside the checkout' ;; esac
root="$(git rev-parse --show-toplevel)"
cd "$root"
case "$out/" in "$root/"*) fail 'evidence directory must be outside the checkout' ;; esac
test "$(git rev-parse HEAD)" = "$product" && test "$(git rev-parse HEAD^{tree})" = "$tree" || fail 'wrong source commit/tree'
if git symbolic-ref --quiet HEAD >/dev/null; then fail 'use a detached worktree'; fi
test -z "$(git status --porcelain)" || fail 'the product checkout must be clean'
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || fail 'requires Apple silicon'
export DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer
[[ -d "$DEVELOPER_DIR" ]] || fail 'missing exact Xcode path'
toolchain="$(xcodebuild -version)"
grep -Fxq 'Xcode 27.2' <<<"$toolchain" && grep -Fxq 'Build version 27B52' <<<"$toolchain" || fail 'wrong Xcode'
[[ "$(xcrun --sdk iphonesimulator --show-sdk-version)" == 27.2 ]] || fail 'wrong iOS simulator SDK'
command -v xcodegen >/dev/null || fail 'XcodeGen is not available; no auto-install'
mkdir "$out"
printf 'product=%s\ntree=%s\nhost=arm64\n%s\n' "$product" "$tree" "$toolchain" > "$out/source.txt"

python3 - "$model" "$runtime" "$runtime_build" <<'PREFLIGHT'
import json, subprocess, sys
model, runtime, build = sys.argv[1:]
def list_of(key):
    return json.loads(subprocess.check_output(["xcrun","simctl","list",key,"-j"],text=True))[key]
d = [x for x in list_of("devicetypes") if x.get("identifier") == model and x.get("name") == "iPhone 18 Pro"]
r = [x for x in list_of("runtimes") if x.get("identifier") == runtime and x.get("version") in ("27.2","27.2.0")
     and x.get("buildversion") == build and x.get("isAvailable") is True]
if len(d) != 1 or len(r) != 1:
    sys.exit("Exact iPhone 18 Pro / normal iOS 27.2 (24B8117) not available; no substitute.")
supported = r[0].get("supportedDeviceTypes")
if supported and not any(isinstance(t, dict) and t.get("identifier") == model for t in supported):
    sys.exit("Exact device not listed on the selected runtime.")
PREFLIGHT
dev="$(xcrun simctl create 'Plugd QA iPhone 18 Pro' "$model" "$runtime")"
test -n "$dev"
cleanup() {
    xcrun simctl shutdown "$dev" >/dev/null 2>&1 || true
    xcrun simctl delete "$dev" >/dev/null 2>&1 || true
}
trap cleanup EXIT
python3 - "$dev" <<'BOOT' 2>&1 | tee "$out/boot.log"
import subprocess, sys
subprocess.run(["xcrun","simctl","bootstatus",sys.argv[1],"-b"],timeout=720,check=True)
BOOT
python3 - "$dev" "$runtime" "$model" "$runtime_build" <<'DEVICE' | tee "$out/device.json"
import json, subprocess, sys
udid, runtime, model, build = sys.argv[1:]
listing = json.loads(subprocess.check_output(["xcrun","simctl","list","devices","-j"],text=True))["devices"]
matches = [x for x in listing.get(runtime, []) if x.get("udid") == udid
           and x.get("deviceTypeIdentifier") == model and x.get("state") == "Booted"]
if len(matches) != 1:
    sys.exit("Exact device wasn't reported Booted.")
print(json.dumps({"udid":udid,"model":"iPhone 18 Pro","deviceType":model,"runtime":runtime,
                  "runtimeBuild":build,"state":"Booted","expectedPortraitPixels":[1206,2622]}))
DEVICE
pixels() {
    python3 - "$1" <<'PNG'
import struct, sys
with open(sys.argv[1],"rb") as f: h = f.read(24)
if len(h) != 24 or h[:8] != b"\x89PNG\r\n\x1a\n" or h[12:16] != b"IHDR" or struct.unpack(">II", h[16:24]) != (1206, 2622):
    sys.exit("Expected unscaled iPhone 18 Pro 1206×2622 PNG: " + sys.argv[1])
PNG
}
xcrun simctl io "$dev" screenshot "$out/boot.png"
pixels "$out/boot.png"
xcrun simctl ui "$dev" content_size large


# Build the shipping app on the same detached source and device, not a substitute mock.
for rec in 'df1e964340a9275025f6183b336fe8807fd9883f Shared/Theme.swift' '89340b4ac9f7dd6af8be8089e51591ee9add7400 Shared/ThemePacks.swift' 'a223e5c557b37dca630885c326f3081c945e1249 Shared/StockArt.swift'; do
  set -- $rec
  test "$(git hash-object "$2")" = "$1" || fail "wrong catalog source"
done
python3 "$here/catalog.py" catalog "$root" > "$out/catalog.tsv"
cmp "$here/catalog.tsv" "$out/catalog.tsv" || fail 'catalog mismatch'
xcrun simctl status_bar "$dev" override --time '9:41' --batteryState charging --batteryLevel 64 --cellularBars 4 --wifiBars 3
python3 tools/pack_iconpacks.py
xcodegen generate
xcodebuild -project Plugd.xcodeproj -scheme Plugd -configuration Debug -sdk iphonesimulator \
  -destination "platform=iOS Simulator,id=$dev" -derivedDataPath "$out/derived" \
  CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES build >"$out/build.log" 2>&1
grep -F '** BUILD SUCCEEDED **' "$out/build.log" || fail "no app build"
app="$out/derived/Build/Products/Debug-iphonesimulator/Plugd.app"
test -d "$app" && test ! -e "$app/embedded.mobileprovision" || fail "wrong bundle"
xcrun lipo "$app/Plugd" -verify_arch arm64
/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist" | grep -Fx "$app_id"
xcrun simctl install "$dev" "$app"
python3 "$here/catalog.py" capture "$dev" "$out" "$scene" "$start" "$stop"
