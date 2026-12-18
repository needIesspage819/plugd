#!/usr/bin/env bash
# Simulator-only. Overlay this test commit into a detached worktree and run from it:
# git worktree add --detach /tmp/plugd-qa FULL_PRODUCT_COMMIT
# cd /tmp/plugd-qa
# git checkout HARNESS_COMMIT -- qa-apply.yml QA/ApplyUITests/PlugdAccessibilityTests.swift tools/run-qa-12mini-accessibility.sh
# bash tools/run-qa-12mini-accessibility.sh FULL_PRODUCT_COMMIT /tmp/plugd-mini-a11y
# No CI workflow, physical phone, profile, credentials, network login, or Apple Account.
set -euo pipefail

expected="$(git rev-parse "$1^{commit}")"
out="$2"
case "$out" in /*) ;; *) echo "Use an absolute output directory." >&2; exit 2 ;; esac
test "$(git rev-parse HEAD)" = "$expected"
git diff --quiet "$expected" -- App Shared Widgets Resources project.yml
grep -q 'accessibilityIdentifier("charging-close")' App/Charge/ChargeView.swift
grep -q 'accessibilityIdentifier("home-signing-help")' App/Home/HomeView.swift
grep -q 'accessibilityIdentifier("signing-expiry-date")' App/Home/HomeView.swift
command -v xcodegen >/dev/null
mkdir -p "$out"
echo "Exact product source: $expected" | tee "$out/source.log"
xcodebuild -version | tee -a "$out/source.log"
python3 tools/pack_iconpacks.py
xcodegen generate --spec qa-apply.yml

# This is the same model/runtime selection used by the green 12-mini Apply-layout probe.
DEV="$(python3 - <<'PY'
import json, subprocess, sys
def listing(kind):
    return json.loads(subprocess.check_output(["xcrun", "simctl", "list", kind, "-j"], text=True))[kind]
model = next((d for d in listing("devicetypes") if d["name"] == "iPhone 12 mini"), None)
if not model:
    sys.exit("Xcode does not expose the iPhone 12 mini device profile.")
runtimes = [
    r for r in listing("runtimes")
    if r.get("isAvailable") and r["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.iOS-")
    and int(r["version"].split(".")[0]) >= 26
]
for runtime in sorted(runtimes, key=lambda r: tuple(map(int, r["version"].split("."))), reverse=True):
    print("Trying iPhone 12 mini on " + runtime["name"] + " (" + runtime["version"] + ")", file=sys.stderr)
    create = subprocess.run(["xcrun", "simctl", "create", "Plugd QA iPhone 12 mini", model["identifier"], runtime["identifier"]], text=True, capture_output=True)
    if create.returncode == 0:
        print(create.stdout.strip())
        break
    print(create.stderr.strip(), file=sys.stderr)
else:
    sys.exit("No compatible iPhone 12 mini on an installed iOS 26+ runtime. No device substitution.")
PY
)"
test -n "$DEV"
cleanup() {
    xcrun simctl shutdown "$DEV" >/dev/null 2>&1 || true
    xcrun simctl delete "$DEV" >/dev/null 2>&1 || true
}
trap cleanup EXIT
xcrun simctl list devices available | grep "$DEV" | tee -a "$out/source.log"
xcrun simctl boot "$DEV"
xcrun simctl bootstatus "$DEV" -b

xd=(-project Plugd.xcodeproj -scheme ApplyQA -destination "platform=iOS Simulator,id=$DEV"
    -parallel-testing-enabled NO -derivedDataPath "$out/derived")
xcodebuild "${xd[@]}" CODE_SIGNING_ALLOWED=NO build-for-testing 2>&1 | tee "$out/build.log"
bundle="$out/derived/Build/Products/Debug-iphonesimulator/Plugd.app"
test -d "$bundle"
test ! -e "$bundle/embedded.mobileprovision"

status=0
run_tests() {
    local name="$1"
    shift
    local result="$out/$name.xcresult"
    if ! xcodebuild "${xd[@]}" -resultBundlePath "$result" "$@" \
            CODE_SIGNING_ALLOWED=NO test-without-building 2>&1 | tee "$out/$name.log"; then
        status=1
    fi
    if [[ -d "$result" ]]; then
        xcrun xcresulttool export attachments --path "$result" --output-path "$out/$name-attachments" || true
        if ! xcrun xcresulttool get test-results summary --path "$result" > "$out/$name-summary.json"; then
            status=1
        elif ! python3 -c 'import json, sys; s=json.load(open(sys.argv[1])); assert s.get("passedTests")==2 and not s.get("failedTests") and not s.get("skippedTests"), s' "$out/$name-summary.json"; then
            status=1
        fi
    else
        status=1
    fi
}
suite=PlugdApplyUITests/PlugdAccessibilityTests
xcrun simctl ui "$DEV" content_size large
standard="$(xcrun simctl ui "$DEV" content_size 2>&1)"
echo "Standard: $standard" | tee -a "$out/source.log"
grep -Eiq 'large|UICTContentSizeCategoryL([^[:alnum:]]|$)' <<<"$standard"
if grep -qi 'accessibility' <<<"$standard"; then exit 2; fi
run_tests standard \
    "-only-testing:$suite/testStandardSizeHidesChargingCloseAndTapRevealsIt" \
    "-only-testing:$suite/testUnsignedSimulatorHomeDoesNotInventSigningCountdown"

xcrun simctl ui "$DEV" content_size accessibility-large
accessibility="$(xcrun simctl ui "$DEV" content_size 2>&1)"
echo "Accessibility: $accessibility" | tee -a "$out/source.log"
test "$standard" != "$accessibility"
grep -qi 'accessibility' <<<"$accessibility"
run_tests accessibility \
    "-only-testing:$suite/testAccessibilitySizeKeepsChargingCloseHittable" \
    "-only-testing:$suite/testSigningHelpShowsFixtureDateAndWindowsStepsAtAccessibilitySize"
exit "$status"
