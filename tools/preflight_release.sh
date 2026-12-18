#!/usr/bin/env bash
# Runs against assets produced in the same Actions job. Never publishes or signs a device.
set -euo pipefail
evidence="$PWD/release-evidence"
mkdir -p "$evidence"
test "$(git rev-parse HEAD)" = "$GITHUB_SHA"
git diff --quiet "$GITHUB_SHA" -- App Shared Widgets project.yml
printf 'source=%s\nrun=%s\n' "$GITHUB_SHA" "$GITHUB_RUN_ID" | tee "$evidence/source.txt"
test -s Plugd.ipa
test -s Plugd-Simulator.zip
shasum -a 256 Plugd.ipa Plugd-Simulator.zip | tee "$evidence/package-sha256.txt"

# This checks archive metadata and the app/widget's packaged App Groups; not device trust.
version=$(awk -F'"' '/^[[:space:]]*MARKETING_VERSION:/ { print $2; exit }' project.yml)
ipa_hash=$(awk '$2 == "Plugd.ipa" { print $1 }' "$evidence/package-sha256.txt")
test -n "$version"
test -n "$ipa_hash"
python3 -B tools/test_preflight_ipa.py | tee "$evidence/ipa-validator-tests.log"
python3 -B tools/preflight_ipa.py Plugd.ipa --version "$version" --build "$GITHUB_RUN_NUMBER" \
  --sha256 "$ipa_hash" --require-app-group | tee "$evidence/ipa-preflight.json"

scratch=$(mktemp -d)
DEV=""
cleanup() {
  local status=$?
  if [[ -n "$DEV" ]]; then
    if (( status != 0 )); then
      xcrun simctl spawn "$DEV" log show --last 6m --style compact --predicate 'process == "Plugd"' > "$evidence/plugd-failure.log" 2>&1 || true
    fi
    xcrun simctl shutdown "$DEV" >/dev/null 2>&1 || true
    xcrun simctl delete "$DEV" >/dev/null 2>&1 || true
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT

swiftc -swift-version 6 -parse-as-library App/Themes/ApplyPhoto.swift tools/test_apply_photos.swift -o "$scratch/photos-test"
"$scratch/photos-test" | tee "$evidence/photos-test.log"
swiftc -O tools/check_release_frame.swift -o "$scratch/check-frame"

# Install the file that would actually be released, not a different build's app.
ditto -x -k Plugd-Simulator.zip "$scratch"
test -f "$scratch/Plugd.app/Info.plist"
archs=$(xcrun lipo -archs "$scratch/Plugd.app/Plugd")
printf 'simulator archs: %s\n' "$archs" | tee "$evidence/simulator-archs.txt"
grep -qw arm64 <<<"$archs"
grep -qw x86_64 <<<"$archs"
DEV=$(python3 - <<'PY'
import json, subprocess, sys
def listing(kind):
    return json.loads(subprocess.check_output(["xcrun", "simctl", "list", kind, "-j"], text=True))[kind]
model = next((x for x in listing("devicetypes") if x["name"] == "iPhone 12 mini"), None)
if model is None:
    sys.exit("iPhone 12 mini is not available; refusing to substitute another phone.")
runtimes = [r for r in listing("runtimes") if r.get("isAvailable") and r["name"].startswith("iOS 26")]
for runtime in sorted(runtimes, key=lambda r: tuple(map(int, r["version"].split("."))), reverse=True):
    create = subprocess.run(["xcrun", "simctl", "create", "Plugd release iPhone 12 mini",
                             model["identifier"], runtime["identifier"]], text=True, capture_output=True)
    if not create.returncode:
        print(f'{model["identifier"]} / {runtime["identifier"]}', file=sys.stderr)
        print(create.stdout.strip())
        break
    print(create.stderr.strip(), file=sys.stderr)
else:
    sys.exit("No compatible iPhone 12 mini / iOS 26 simulator is installed.")
PY
)
xcrun simctl list devices available | grep -F "$DEV" | tee "$evidence/device.txt"
xcrun simctl boot "$DEV"
xcrun simctl bootstatus "$DEV" -b
xcrun simctl status_bar "$DEV" override --time 9:41
xcrun simctl install "$DEV" "$scratch/Plugd.app"
installed=$(xcrun simctl get_app_container "$DEV" com.plugd.app app)
cmp "$scratch/Plugd.app/Plugd" "$installed/Plugd"

capture() {
  local screen="$1" theme="$2" mode="$3" launch pid pause attempt shot index=0 stem="$1-$2"
  shift 3
  for attempt in cold warm; do
    xcrun simctl terminate "$DEV" com.plugd.app >/dev/null 2>&1 || true
    launch=$(xcrun simctl launch "$DEV" com.plugd.app -snapshot "$screen" -snapTheme "$theme")
    echo "$stem $attempt: $launch" | tee -a "$evidence/launches.txt"
    pid=$(printf '%s\n' "$launch" | awk '/com[.]plugd[.]app: [0-9]+$/ {print $NF}')
    [[ "$pid" =~ ^[0-9]+$ ]] || return 1
    # Retry on slow startup; do not accept a blank/splash/SpringBoard frame.
    for pause in 6 5 8; do
      index=$((index + 1))
      sleep "$pause"
      kill -0 "$pid" || break
      shot="$evidence/$stem-$index.png"
      xcrun simctl io "$DEV" screenshot "$shot"
      kill -0 "$pid" || break
      if "$scratch/check-frame" "$shot" "$mode" "$@" > "$evidence/$stem-$index.txt" 2>&1; then
        cp "$shot" "$evidence/$stem.png"
        cp "$evidence/$stem-$index.txt" "$evidence/$stem.txt"
        return 0
      fi
    done
  done
  echo "::error::No valid foreground render of $screen / $theme on iPhone 12 mini"
  return 1
}

# These launch real Home and Apply SwiftUI views. No seeded "apply-progress" success fixture.
capture home harvest art "Harvest" "Pumpkin, wheat and wool"
capture home tokyoNeon art "City Neon" "Wet streets and signs"
capture apply-all tokyoNeon text "Setup options" "Start setup"
harvest=$(sed -n 's/^art-sha256=//p' "$evidence/home-harvest.txt")
neon=$(sed -n 's/^art-sha256=//p' "$evidence/home-tokyoNeon.txt")
test -n "$harvest"
test -n "$neon"
test "$harvest" != "$neon"
printf '%s\n' 'Focused preflight passed: 12 mini Home/Apply renders and real Photos retry logic; not a physical-device installation.' | tee "$evidence/result.txt"
