#!/usr/bin/env bash
# Run from a clean, detached worktree on an authorized Mac. No release or network operations.
set -euo pipefail
fail() { printf '18 Pro simulator QA: %s\n' "$*" >&2; exit 2; }
here="$(cd "$(dirname "$0")" && pwd)"
product=8b899528d8c837bcb1a527b7eda7a912840f8dcb
tree=8b9bfa819604c06ecb0174607d2d0b9e0e91b9bd
model=com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro
runtime=com.apple.CoreSimulator.SimRuntime.iOS-27-2
runtime_build=24B8117
app_id=com.plugd.app
theme=blackIris
out="${1:-}"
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

mkdir -p QA/ApplyUITests
cp "$here/qa-apply.yml" qa-apply.yml
cp "$here/"Plugd{ProActualEntry,ThemeSearchRecovery}Tests.swift QA/ApplyUITests/
python3 tools/pack_iconpacks.py
xcodegen generate --spec qa-apply.yml
opts=(-project Plugd.xcodeproj -scheme ApplyQA -destination "platform=iOS Simulator,id=$dev"
      -parallel-testing-enabled NO -derivedDataPath "$out/derived" CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES)
xcodebuild "${opts[@]}" build-for-testing 2>&1 | tee "$out/build.log"
bundle="$out/derived/Build/Products/Debug-iphonesimulator/Plugd.app"
test -d "$bundle"
test ! -e "$bundle/embedded.mobileprovision"
xcrun lipo "$bundle/Plugd" -verify_arch arm64
xcrun lipo "$bundle/Plugd" -archs | tee "$out/app-arch.txt"
for name in blackIris.jpg blackIris_1.jpg blackIris_w1.jpg blackIris_w2.jpg blackIris_w3.jpg; do
    cmp "Resources/Photos/$name" "$bundle/Photos/$name"
done
for name in blackIris_c1.webp blackIris_c2.webp; do
    cmp "Resources/Cutouts/$name" "$bundle/Cutouts/$name"
done

status=0
test_group() {
    local name="$1" case_count="$2" suite="$3" result="$out/$1.xcresult"
    if ! xcodebuild "${opts[@]}" -resultBundlePath "$result" \
        "-only-testing:PlugdApplyUITests/$suite" test-without-building 2>&1 | tee "$out/$name.log"; then
        status=1
    fi
    if ! xcrun xcresulttool get test-results summary --path "$result" > "$out/$name-summary.json"; then
        status=1
    elif ! python3 - "$out/$name-summary.json" "$case_count" <<'RESULT'
import json, sys
with open(sys.argv[1]) as f: s = json.load(f)
if s.get("passedTests") != int(sys.argv[2]) or s.get("failedTests") or s.get("skippedTests"):
    sys.exit("Unexpected test counts: " + repr(s))
devs = s.get("devicesAndConfigurations", [])
if not devs or any(d["device"]["modelName"] != "iPhone 18 Pro" or d["device"]["osVersion"] not in ("27.2","27.2.0")
                  or d["device"]["architecture"] != "arm64" for d in devs):
    sys.exit("Unexpected XCResult target.")
RESULT
    then
        status=1
    fi
    if [[ -d "$result" ]]; then
        xcrun xcresulttool export attachments --path "$result" --output-path "$out/$name-attachments" || true
    fi
}
# The newly created device runs onboarding before the seeded search fixture.
test_group fresh 1 PlugdProActualEntryTests
test_group search 2 PlugdThemeSearchRecoveryTests

xcrun simctl install "$dev" "$bundle"
mkdir "$out/shots"
for scene in preview-home preview-lock charging; do
    xcrun simctl terminate "$dev" "$app_id" >/dev/null 2>&1 || true
    launched="$(xcrun simctl launch "$dev" "$app_id" -snapshot "$scene" -snapTheme "$theme" -plugd.chargeStyle rings -plugd.liveCharging YES)"
    printf '%s %s\n' "$scene" "$launched" >> "$out/captures.log"
    pid="${launched##* }"
    [[ "$pid" =~ ^[0-9]+$ ]] || fail 'could not identify launched Plugd process'
    sleep 12
    kill -0 "$pid" 2>/dev/null || fail "Plugd exited before $scene capture"
    shot="$out/shots/$scene-$theme.png"
    xcrun simctl io "$dev" screenshot "$shot"
    pixels "$shot"
done
shasum -a 256 "$out/shots/"*.png > "$out/capture-sha256.txt"
test "$(cut -d ' ' -f1 "$out/capture-sha256.txt" | sort -u | wc -l | tr -d ' ')" = 3
exit "$status"
