#!/usr/bin/env bash
# Run only on a disposable Apple-silicon macOS CI host. Leaves no simulator behind.
set -euo pipefail
out="${1:?absolute path to a fresh output folder outside the checkout}"
[[ "$out" = /* && ! -e "$out" && "$(uname -m)" = arm64 ]]
mkdir -p "$out"
export DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer
xcodebuild -version | tee "$out/toolchain.txt"
grep -Fxq 'Xcode 27.2' "$out/toolchain.txt"
grep -Fxq 'Build version 27B52' "$out/toolchain.txt"
[[ "$(xcrun --sdk iphonesimulator --show-sdk-version)" = 27.2 ]]
git rev-parse HEAD > "$out/tested-source.txt"
xcrun simctl list runtimes -j > "$out/runtimes.json"
xcrun simctl list devicetypes -j > "$out/types.json"
runtime=com.apple.CoreSimulator.SimRuntime.iOS-27-2
model() {
  python3 - "$out/runtimes.json" "$out/types.json" "$runtime" "$1" <<'PY'
import json, sys
runtime, name = sys.argv[3:]
rr = [r for r in json.load(open(sys.argv[1]))["runtimes"] if r["identifier"] == runtime and r["isAvailable"] and r["buildversion"] == "24B8117"]
if len(rr) != 1:
    sys.exit("Exact iOS 27.2 runtime (24B8117) unavailable")
choices = [t for t in json.load(open(sys.argv[2]))["devicetypes"] if t["name"] == name]
if not choices:
    sys.exit(3)
if len(choices) != 1:
    sys.exit("Ambiguous simulator type: " + name)
allowed = rr[0].get("supportedDeviceTypes")
if allowed and choices[0]["identifier"] not in [d["identifier"] for d in allowed]:
    sys.exit(3)
print(choices[0]["identifier"])
PY
}
big="$(model 'iPhone 18 Pro Max')"
mini=''
if mini="$(model 'iPhone 12 mini')"; then :
else rc=$?; [[ "$rc" -eq 3 ]] || exit "$rc"; printf '%s\n' 'Not run: 12 mini unsupported by selected runtime.' > "$out/compact-status.txt"; fi
xcodegen generate --spec qa-native-setup.yml
python3 tools/pack_iconpacks.py
scheme=(-project Plugd.xcodeproj -scheme NativeSetupQA -derivedDataPath "$out/build"
        -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES)
xcodebuild "${scheme[@]}" -destination 'generic/platform=iOS Simulator' build-for-testing > "$out/build.log" 2>&1 ||
  { tail -100 "$out/build.log"; exit 1; }
dev=''
cleanup() {
  if [[ -n "$dev" ]]; then xcrun simctl shutdown "$dev" >/dev/null 2>&1 || true; xcrun simctl delete "$dev" >/dev/null 2>&1 || true; fi
  dev=''
}
trap cleanup EXIT
test_flow() {
  local udid_dir="$1" label="$2" name="$3"
  mkdir "$udid_dir"
  local code=0
  xcodebuild "${scheme[@]}" -destination "platform=iOS Simulator,id=$dev" -resultBundlePath "$udid_dir/Setup.xcresult" \
    "-only-testing:PlugdNativeSetupTests/PlugdNativeSetupTests/$name" \
    test-without-building > "$udid_dir/test.log" 2>&1 || code=$?
  if [[ -d "$udid_dir/Setup.xcresult" ]]; then
    xcrun xcresulttool get test-results summary --path "$udid_dir/Setup.xcresult" > "$udid_dir/summary.json"
    xcrun xcresulttool export attachments --path "$udid_dir/Setup.xcresult" --output-path "$udid_dir/captures" || code=1
  fi
  if [[ "$code" -ne 0 ]]; then tail -100 "$udid_dir/test.log"; return "$code"; fi
  python3 - "$udid_dir/summary.json" "$label" <<'PY'
import json, sys
s=json.load(open(sys.argv[1]))
assert s.get("passedTests")==1 and not s.get("failedTests") and not s.get("skippedTests"), s
dev=[x["device"] for x in s.get("devicesAndConfigurations",[])]
assert dev and all(d["modelName"]==sys.argv[2] and d["architecture"]=="arm64" and d["osVersion"] in ("27.2","27.2.0") for d in dev),dev
PY
}
exercise() {
  local key="$1" dtype="$2" label="$3" udid_dir
  udid_dir="$out/$key"; mkdir "$udid_dir"
  dev="$(xcrun simctl create "Plugd QA $key" "$dtype" "$runtime")"
  python3 - "$dev" <<'PY'
import subprocess, sys
subprocess.run(["xcrun","simctl","bootstatus",sys.argv[1],"-b"], check=True, timeout=630)
PY
  printf '%s\n' "$label" > "$udid_dir/expected-model.txt"
  xcrun simctl ui "$dev" content_size large
  # Separate invocations, so original native entry always gets a pristine install.
  test_flow "$udid_dir/native" "$label" testNativeThemeFromHomeAndDetailSurvivesRelaunch
  test_flow "$udid_dir/checkpoint-and-artwork" "$label" testSetupCheckpointAndOptInAppShortcutArtwork
  cleanup
}
exercise pro-max "$big" 'iPhone 18 Pro Max'
if [[ -n "$mini" ]]; then exercise mini "$mini" 'iPhone 12 mini'; printf '%s\n' 'Passed: 12 mini native entry.' > "$out/compact-status.txt"; fi
