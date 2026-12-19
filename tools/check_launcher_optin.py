"""Source-contract smoke check. Run from any checkout; no Xcode required.

Covers the real Icons tab's first-run/review/export wiring. It doesn't replace
iOS tests of profile installation, app launches, or system confirmations.
"""
from pathlib import Path
import sys

repo = Path(sys.argv[1]) if len(sys.argv) == 2 else Path(__file__).resolve().parents[1]
store = (repo / "App/Icons/IconEngine.swift").read_text()
view = (repo / "App/Icons/IconsView.swift").read_text()
init = store.split("    init() {", 1)[1].split("    var allApps:", 1)[0]
device_init = init.split("if Snapshot.isOn {", 1)[0]
review = view.split("struct IconExportSheet: View", 1)[1].split("// MARK: - Edit one icon", 1)[0]
open_callers = [line.strip() for line in review.splitlines() if "install()" in line]

checks = {
    "empty first run / saved picks unchanged": "var selected: [String] = []" in store
        and "saved = s" in device_init and "saved.selected" not in device_init,
    "no picker infers app identity from URL handler": "onPhoneIDs()" not in store + view,
    "empty selection cannot enter export": ".disabled(store.selectedApps.isEmpty)" in view,
    "empty selection cannot build a profile": "!store.selectedApps.isEmpty else { return }" in review
        and "guard !payloads.isEmpty else { return nil }" in store,
    "only chosen apps go into this profile": "IconPackBuilder.build(apps: store.selectedApps," in review
        and "PreviewApps" not in review,
    "live export requires consent + prepared selection": open_callers == ["install()", "private func install() {"]
        and ('''Button {
                            install()
                        } label:''' in review)
        and ".disabled(building || pack == nil || store.selectedApps.isEmpty)" in review
        and "guard !store.selectedApps.isEmpty, let data = pack else" in review,
    "review gives count and native behavior before export": "IconProfileHelp.count(store.selectedApps.count)" in review
        and review.index("Your real app icons stay where they are") < review.index("install()")
        and "can open Safari" in review,
    "existing large selections inspectable / clearable": "See all selected apps" in review
        and "Clear picks and choose again" in review and "store.saved.selected.removeAll()" in review,
    "undo only named launcher profile": "Plugd · [theme] icons" in view
        and '"PayloadType": "com.apple.webClip.managed"' in store
        and '"IsRemovable": true' in store,
}
for label, ok in checks.items():
    print(("PASS" if ok else "FAIL"), label)
raise SystemExit(0 if all(checks.values()) else 1)
