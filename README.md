# Plugd

Your own phone customizer for iPhone: charging screen, charge countdown on the Lock Screen, widgets, and (next) wallpapers, icon packs and AI themes.

Works on iOS 26 and newer (iPhone 12 mini on iOS 26 and iPhone 18 on iOS 27).

## Get the app (Windows, no Mac)

Every push to `main` builds a new `Plugd.ipa` on a GitHub Mac.

1. Open this repo's **Releases** page and download the newest `Plugd.ipa`.
2. On your PC, install **iTunes** (from apple.com, not the Microsoft Store) and **Sideloadly** (sideloadly.io).
3. Plug the iPhone into the PC with a cable and tap **Trust** on the phone.
4. Open Sideloadly, drag `Plugd.ipa` in, type your Apple ID, press **Start**. Enter your Apple ID password and any code Apple sends.
5. On the iPhone: **Settings > Privacy & Security > Developer Mode** > on. The phone restarts; confirm.
6. If the app won't open: **Settings > General > VPN & Device Management**, tap your Apple ID, tap **Trust**.

Free Apple ID: the app stops after 7 days. Turn on auto-refresh in Sideloadly (Wi-Fi sync), or install it again.

## Set up the charging screen

1. Shortcuts app > **Automation** > **+** > **Charger** > **Is Connected** > **Run Immediately**.
2. Add the action **Show Charging Screen** (Plugd). Done.
3. Plug in: Plugd opens with the animation and puts a charge bar and countdown on the Lock Screen.

## Test checklist (v0.1)

- [ ] App installs and opens
- [ ] Charging screen shows % and time to full
- [ ] Info tab: "Start test Live Activity" shows on the Lock Screen
- [ ] Battery widget shows % on Home and Lock Screen
- [ ] Charger automation opens Plugd

## How it's built

- Swift / SwiftUI, WidgetKit, ActivityKit, App Intents
- `project.yml` (XcodeGen) makes the Xcode project on the build Mac
- `.github/workflows/build.yml` builds the unsigned IPA and publishes a release
