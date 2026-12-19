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
  mkdir "$udid_dir" || return $?
  local code=0
  xcodebuild "${scheme[@]}" -destination "platform=iOS Simulator,id=$dev" -resultBundlePath "$udid_dir/Setup.xcresult" \
    "-only-testing:PlugdNativeSetupTests/PlugdNativeSetupTests/$name" \
    test-without-building > "$udid_dir/test.log" 2>&1 || code=$?
  if [[ -d "$udid_dir/Setup.xcresult" ]]; then
    xcrun xcresulttool get test-results summary --path "$udid_dir/Setup.xcresult" > "$udid_dir/summary.json" || code=1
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
  udid_dir="$out/$key"; mkdir "$udid_dir" || return $?
  dev="$(xcrun simctl create "Plugd QA $key" "$dtype" "$runtime")" || return $?
  python3 - "$dev" <<'PY' || { cleanup; return 1; }
import subprocess, sys
subprocess.run(["xcrun","simctl","bootstatus",sys.argv[1],"-b"], check=True, timeout=630)
PY
  printf '%s\n' "$label" > "$udid_dir/expected-model.txt"
  xcrun simctl ui "$dev" content_size large || { cleanup; return 1; }
  if [[ "${PLUGD_SETTINGS_X_ONLY:-0}" = 1 ]]; then
    local code=0
    test_flow "$udid_dir/checkpoint" "$label" testSetupCheckpointRestoreCancelAndPersistence || code=$?
    if [[ "${PLUGD_THEME_SEARCH_CASE:-0}" = 1 ]]; then
      test_flow "$udid_dir/theme-search" "$label" testThemeSearchClearsInPlaceAndRestoresBrowseWhenDone || code=$?
    fi
    cleanup
    return "$code"
  fi
  # Separate invocations, so original native entry always gets a pristine install.
  local failed=0
  test_flow "$udid_dir/native" "$label" testNativeThemeFromHomeAndDetailSurvivesRelaunch || failed=1
  test_flow "$udid_dir/charge-picker" "$label" testChargeCardIconPickerPreviewAndPersistence || failed=1
  test_flow "$udid_dir/checkpoint" "$label" testSetupCheckpointRestoreCancelAndPersistence || failed=1
  test_flow "$udid_dir/shortcut-artwork" "$label" testExplicitShortcutArtworkDoesNotOpenSafari || failed=1
  # A deterministic original PNG imported into the real Photos library.
  # It is input artwork for the manual route; no model is called or mocked.
  python3 - "$udid_dir/qa-create-lantern.png" <<'PY' || { cleanup; return 1; }
import struct, sys, zlib
w, h = 192, 416
rows = []
for y in range(h):
    row = bytearray()
    for x in range(w):
        lantern = max(0, 64 - (abs(x-78) * 2 + abs(y-126)))
        row.extend((14 + y*70//h + lantern*2, 28 + x*76//w + lantern, 58 + (h-y)*82//h))
    rows.append(b"\0" + row)
def chunk(mark, data):
    return struct.pack(">I", len(data)) + mark + data + struct.pack(">I", zlib.crc32(mark+data))
with open(sys.argv[1], "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n")
    f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)))
    f.write(chunk(b"IDAT", zlib.compress(b"".join(rows))))
    f.write(chunk(b"IEND", b""))
PY
  xcrun simctl addmedia "$dev" "$udid_dir/qa-create-lantern.png" || { cleanup; return 1; }
  test_flow "$udid_dir/create" "$label" testCreateRealEntryAndImportWithoutAIDoesNotBreakExistingRoutes || failed=1
  cleanup
  return "$failed"
}
failed=0
exercise pro-max "$big" 'iPhone 18 Pro Max' || failed=1
if [[ "${PLUGD_SETTINGS_X_ONLY:-0}" = 1 && -z "$mini" ]]; then
  failed=1 # The focused gate must verify both exact devices.
fi
if [[ -n "$mini" ]]; then
  if exercise mini "$mini" 'iPhone 12 mini'; then
    if [[ "${PLUGD_SETTINGS_X_ONLY:-0}" = 1 ]]; then
      printf '%s\n' 'Passed: 12 mini Settings X and checkpoint.' > "$out/compact-status.txt"
    else
      printf '%s\n' 'Passed: 12 mini native setup, checkpoint, Create Photo, and charging icon picker.' > "$out/compact-status.txt"
    fi
  else
    printf '%s\n' 'Failed: one or more 12 mini regressions; inspect device results.' > "$out/compact-status.txt"
    failed=1
  fi
fi
exit "$failed"
