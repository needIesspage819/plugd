# Plugd bug hunt (Dec 18)

Ranked worst first. Line numbers are from commit 397a156. "Fixed" items are done on branch `swarm/qa`; the rest are
in files other workers own, so each has a minimal fix to paste.

## Fixed on swarm/qa

- `App/Onboarding/OnboardingView.swift:45` theme picker was a plain `HStack` over all ~80 gallery themes, so first
  launch decoded every 720x1561 photo at once (~4.5 MB each, ~350 MB). Now `LazyHStack`.
- `OnboardingView.swift:10` said "18 ready themes"; now uses `ThemeLibrary.gallery.count`.
- `OnboardingView.swift:7` "Show welcome again" started on the fallback theme and "Start with ..." then replaced the
  user's theme. Now starts on `app.themeID`.
- `App/More/SettingsView.swift:154` widget gallery drew ~35 faces (photos + cutouts) at once. Now `LazyHStack`.
- `AppState.autoChargeScreen` had no switch anywhere (only Reset could touch it). Added a toggle in Settings > Feel.
- README pointed at `*__neonVolt.jpg` shots that CI no longer makes (now tokyoNeon). CREDITS said "no images are
  bundled", which is no longer true; added a Floating objects section.
- CI, see the end.

## Fixed on swarm/fixes (Dec 18, after wave 1)

- 2: `PhotoBank.thumbnail(data, maxSide:)` (ImageIO) decodes picks straight to 1600/2000 px. Used in PhotoTheme, Home,
  Icons (x2), ObjectStudio (x2).
- 3: `StockArt.inWidget`; in the widget the PhotoBank cache holds 3 and Cutouts 6 (app: 24 / 120). `trimmed` still
  runs in the widget but now under the cap.
- 5: full-size download only saves when it is >1.2x taller and the same shape as the bundled photo; otherwise an empty
  marker file stops re-downloads (HTML page included). Cache folder renamed `FullPhotos2` so old bad copies are ignored.
- 6: not changed. The charge worker already sets `staleDate = fullAt` and the faces show "Should be full" when stale.
  A 20-minute stale date would flag every normal background charge, so the unplug-while-asleep case stays.
- 7: `liveActivity`, `notifyFull`, `notify80` changes call `updateActivity()` right away.
- 8: `IconPackBuilder.build` is `async` (yields per icon). Export sheet builds once on open (Install disabled meanwhile),
  rebuilds when Full screen flips, and Install reuses it. ApplyAll awaits it.
- 9: Shuffle uses `randomElement() ?? specs.first`; deleting a theme removes it from favorites.
- 10: share links keep only `b:` photo names without `/` or `..`; `iconsFrom`/`objectsFrom` must be built-in ids.
- 11: profile server binds `127.0.0.1` only; URL is `http://127.0.0.1:<port>/...`.
- 12: Live Activity restarts in the new theme when the theme changes while charging; LiveExporter repeats the last
  frame on a render miss and always deletes temp files (`defer`); `Cutouts.forget` clears 1...41; Charge options divider.
  Not done: ThemeEntityQuery (needs item 1), Home season-row frame rate.
- Owner rule: quote widget mock (`App/Themes/Mocks.swift`) now puts the author above the quote.

## 1. HIGH: widgets and Live Activity can't see anything the app saves (no App Group)

Fixed on swarm2/group: `Shared/SharedStore.swift` (group defaults + container, falls back when missing), AppState and
BatteryMonitor mirror theme / custom themes / lastRate and reload widgets, PhotoBank folder in the group (old photos
copied), ThemeEntity + Live Activity resolve custom themes, CI ad-hoc signs the IPA with the entitlements.

- `Shared/PlugdIntents.swift:15` `ThemeEntity.current` reads `UserDefaults.standard` in the widget process, which is
  not the app's defaults. Every widget left on "theme: none" shows `ThemeLibrary.fallback`, never the app's theme.
- Same for `ChargeMath.swift:33` (`plugd.lastRate`), `PhotoBank.folder` (widget's own Documents, so photo themes and
  their lifted objects never show in widgets), custom themes (Live Activity `themeName` of a custom theme falls back).
- Nothing in the app calls `WidgetCenter.shared.reloadAllTimelines()`, so even with shared storage, `StickerProvider`
  (policy `.never`) would never change.
- `project.yml` has no `entitlements` for either target.

Fix:

```yaml
# project.yml, under targets.Plugd and targets.PlugdWidgets (same group id in both)
    entitlements:
      path: App/Plugd.entitlements          # Widgets/PlugdWidgets.entitlements for the widget
      properties:
        com.apple.security.application-groups: [group.com.plugd.app]
```

```swift
// Shared: one place for both targets
extension UserDefaults { static let plugd = UserDefaults(suiteName: "group.com.plugd.app") ?? .standard }
// PhotoBank.folder: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.plugd.app")
//     ?? <current Documents path>, then "PhotoThemes"
// AppState: private let d = UserDefaults.plugd (and in init); PlugdIntents/ChargeMath/BatteryMonitor: UserDefaults.plugd
// AppState.themeID didSet and customThemes didSet: WidgetCenter.shared.reloadAllTimelines()  (import WidgetKit)
```

Risk: the CI build has `CODE_SIGNING_ALLOWED=NO`, so entitlements are not embedded at all. They only survive if the
device build is ad-hoc signed (`CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- CODE_SIGN_ENTITLEMENTS=...`, like the
sim build) and Sideloadly keeps app groups on a free Apple ID. Needs one real phone test before relying on it. Add a
fallback: if `containerURL` is nil, keep today's behavior.

## 2. HIGH: photo picks decode at full camera size on the main thread

`UIImage(data:)` then `PhotoBank.downscale` draws the full image. A 24 MP photo is ~100 MB decoded, 48 MP ~190 MB,
and `PhotoTheme.load` does up to 6 in a row. Hitch plus jetsam risk.
Sites: `App/Themes/PhotoTheme.swift:310`, `App/Home/HomeView.swift:91`, `App/Icons/IconsView.swift:53` and `:457`,
`App/Wallpapers/ObjectStudio.swift:441` and `:458` (and `SubjectLift.lift` downscales the full image again).

Fix (one helper in `Shared/PhotoBank.swift`, then replace each `UIImage(data: data)` + `downscale`):

```swift
import ImageIO
/// Decodes straight to a small size (orientation applied), never the full camera bitmap.
static func thumbnail(_ data: Data, maxSide: CGFloat) -> UIImage? {
    guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                 kCGImageSourceCreateThumbnailWithTransform: true,
                                 kCGImageSourceShouldCacheImmediately: true,
                                 kCGImageSourceThumbnailMaxPixelSize: maxSide]
    return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary).map { UIImage(cgImage: $0) }
}
// e.g. PhotoTheme.swift:310
if let data = try? await item.loadTransferable(type: Data.self), let img = PhotoBank.thumbnail(data, maxSide: 1600) { imgs.append(img) }
```

## 3. HIGH: widget extension memory (limit ~30 MB for the whole extension process)

- `Shared/Cutouts.swift:7` `NSCache` has no limit; cutouts are up to 1024x1024 (4 MB decoded). One process renders
  every Plugd widget on the phone, so several object widgets in different themes stack up.
- `Shared/PhotoBank.swift:9` `countLimit = 24` of 720x1561 photos = up to ~108 MB in the widget.
- `ExtraFaces.swift:92` calls `Cutouts.trimmed` in a widget: a full RGBA copy plus a per-pixel Swift loop.
- NSCache only empties on memory warnings; widget extensions get killed first (blank/placeholder widgets).

Fix:

```swift
// Shared/StockArt.swift (or a tiny Shared helper)
static let inWidget = Bundle.main.bundleURL.pathExtension == "appex"
// PhotoBank cache:  c.countLimit = StockArt.inWidget ? 3 : 24
// Cutouts cache:    private static let cache: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.countLimit = StockArt.inWidget ? 6 : 120; return c }()
```

## 4. HIGH: battery widgets show a stale % for up to an hour

`Widgets/PlugdWidgets.swift:46-51` builds 60 per-minute entries that all carry the battery level read once, then
`.after(now + 3600)`. The app never asks for a reload when the level changes. Battery, Power Object and other battery
faces lag up to 60 minutes (and 60 renders per refresh per widget eats the widget CPU budget).

Fix: keep the per-minute entries for clocks but refresh battery kinds sooner, and nudge from the app:

```swift
// PlugdProvider.timeline
let entries = (0..<15).map { ... }                                       // 15 min, not 60
return Timeline(entries: entries, policy: .after(now.addingTimeInterval(15 * 60)))
// App/PlugdApp.swift .onChange(of: battery.level) / .onChange(of: battery.isCharging)
WidgetCenter.shared.reloadTimelines(ofKind: "PlugdBattery"); WidgetCenter.shared.reloadTimelines(ofKind: "PlugdPowerObject")
```

## 5. HIGH: "full size" download makes 24 wallpapers worse, and one URL is a web page

`Shared/StockArt.swift:47-69` `prefetchFull` replaces the bundled 720x1561 portrait with `credits.full`, and
`photo()` then prefers it. For 24 tall wallpapers the "full" file is smaller or landscape: stocksnap `960w`
(candyCane, chalkboard, poolDay, popArt, silentNight, vaporwave), rawpixel `editor_1024` (arcade, crush, jellyfish,
neonVolt) and 1920px Wikimedia landscapes (height 1280 < 1561). After the first apply the wallpaper is blurrier and the
curated crop is lost. `heroSplash.full` is an HTML page, so it re-downloads on every apply and never saves.

Fix in the download callback:

```swift
let bundledH = bundle.url(forResource: name, withExtension: "jpg", subdirectory: "Photos")
    .flatMap { UIImage(contentsOfFile: $0.path)?.size.height } ?? 0
guard img.size.height * img.scale > bundledH * 1.2 else { return }   // only ever an upgrade
```

## 6. MEDIUM: Live Activity keeps "charging" after unplug while Plugd is in the background

No background mode, so `BatteryMonitor` stops when the app is suspended and `LiveActivityManager.endAll()` only runs
on the next open (`PlugdApp.swift:48`). The Lock Screen keeps counting down to "full" for hours. `staleDate` is
`fullAt`, and `ChargeLockFace` never checks staleness.

Fix: mark it stale early and say so in the view.

```swift
// LiveActivityManager.startOrUpdate
let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(20 * 60))
// ChargeLiveActivity (Widgets/PlugdWidgets.swift:258): pass ctx.isStale; when true, show the last % with
// "Open Plugd to refresh" instead of the running timer.
```

## 7. MEDIUM: switches don't apply until the next 1% change

`PlugdApp.swift:31-34` only reacts to `battery.isCharging/level/rate`. Turning off "Notify when full" mid-charge still
fires the pending alert; turning off the Live Activity leaves it up. Applies to the Charge tab and Settings toggles.

```swift
// App/PlugdApp.swift, next to the other onChange lines
.onChange(of: app.liveActivity) { _, _ in if battery.isCharging { updateActivity() } else { LiveActivityManager.endAll() } }
.onChange(of: app.notifyFull) { _, _ in updateActivity(); if !battery.isCharging { ChargeNotifier.cancel() } }
.onChange(of: app.notify80) { _, _ in updateActivity(); if !battery.isCharging { ChargeNotifier.cancel() } }
```

## 8. MEDIUM: icon pack is built twice, synchronously, on the main thread

`App/Icons/IconsView.swift:335` builds the whole pack in `onAppear` (sheet freezes while N ImageRenderers run), then
`install()` (`:365`) builds it again. `building = true` never paints because the build blocks the same run loop.
Also `prepare()` keeps a file made with the old Full screen setting if the user flips it.

Fix: make `IconPackBuilder.build` `async` with `await Task.yield()` after each icon (like `IconMaker.swift:239`), cache
the `Data` from `prepare()` keyed by `fullScreen`, and reuse it in `install()`.

## 9. MEDIUM: Shuffle Wallpaper shortcut can crash

`App/Core/AppIntents.swift:93` `choices.randomElement()!`. `AppState.deleteCustomTheme` (`AppState.swift:89`) never
removes the id from `favorites`, and unknown ids map to the fallback theme. Two deleted favorites give two identical
specs; if the last pick was that spec, the filter empties the list and the force unwrap crashes the background run.

```swift
// AppIntents.swift:93
guard let pick = choices.randomElement() ?? specs.first else { throw PlugdIntentError.noImage }
// AppState.deleteCustomTheme
favorites.removeAll { $0 == id }
```

## 10. MEDIUM: theme share links are trusted as-is

`Shared/Theme.swift:395` decodes the whole theme from `plugd://theme?d=...`, including `photos`, `iconsFrom`,
`objectsFrom`. `photos` names go straight into `PhotoBank.folder.appendingPathComponent(name)`, and deleting that
theme runs `PhotoBank.delete(p)`, so a crafted link like `../../Library/Preferences/...` deletes files in Plugd's
sandbox. A sender's photo theme also arrives with photo names that don't exist here.

```swift
// fromShareURL, before return
t.photos = t.photos?.filter { $0.hasPrefix("b:") && !$0.contains("/") }
if let s = t.iconsFrom, !ThemeLibrary.all.contains(where: { $0.id == s }) { t.iconsFrom = nil }
if let s = t.objectsFrom, !ThemeLibrary.all.contains(where: { $0.id == s }) { t.objectsFrom = nil }
```

## 11. MEDIUM: icon profile server is open to the whole Wi-Fi

`App/Icons/IconEngine.swift:617` `NWListener(using: .tcp, on: port)` binds every interface for up to 5 minutes, so
anyone on the same network can fetch the profile (and it can trigger the Local Network prompt; there is no
`NSLocalNetworkUsageDescription`). Safari only needs loopback.

```swift
let params = NWParameters.tcp
params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: nwPort)
guard let l = try? NWListener(using: params) else { continue }
// and serve() returns http://127.0.0.1:\(port)/plugd.mobileconfig
```

## 12. LOW

- `Shared/PlugdIntents.swift:19` `ThemeEntityQuery` only lists `ThemeLibrary.all`: Set Theme shortcut and widget
  settings can't pick the user's own themes (needs item 1 first).
- `LiveActivityManager.swift:20` theme is fixed when the activity starts; changing theme while charging keeps the old
  look. End and restart it in `AppState.apply` when `Activity.activities` is not empty.
- `App/Live/LiveExporter.swift:95` a nil `cgImage` skips a frame (stutter) and, if it is the middle frame, fails the
  Live Photo with "Could not make the still photo". Temp .mov/.jpg leak when anything throws (use `defer`).
- `Shared/Cutouts.swift:33` `forget` clears c1...38 but objects go to c41.
- `App/Charge/ChargeView.swift:130` missing `Divider()` between "Show seconds" and "Live background".
- Home "season" row runs a `LiveSceneView` at 15 fps per visible card; in December that's every Christmas theme.
  Fine on a 17 Pro, but it keeps the GPU busy while the Home tab is idle.

## Checked, no problem found

Info.plist has `NSPhotoLibraryAddUsageDescription` (add-only saves), `NSSupportsLiveActivities`, the `plugd` URL
scheme and exactly 50 query schemes (the iOS cap; adding one more silently stops `canOpenURL` for the extras). No
background modes are needed for what the code does today. No `try!`/`as!`; the few `!` are on constant URLs. Widget
URLs (`plugd://charge`) match `onOpenURL`.

## CI (`.github/workflows/build.yml`), done on swarm/qa

- `probe15` ran on every push on a second macOS runner (report only, ~5-10 min of macOS minutes). Now manual runs only.
- "Get Xcode 16 widgets" could never work: `download-artifact@v4` without `run-id` only sees the current run and no
  job here makes `widgets-x16`. Removed it and the dead branch in Pack IPA. Same dead x16 step removed from
  `codemagic.yaml` (the Dec 17 note says no Xcode 16 has the clock effect anyway).
- Simulator build compiled arm64 and x86_64 every push. Now arm64 only (the runner and screenshots are arm64), both
  only on `[release]`/manual runs where the Appetize zip ships. Also `COMPILER_INDEX_STORE_ENABLE=NO`. Expect several
  minutes saved per push.
- `brew install xcodegen` no longer auto-updates Homebrew first; IPA zip uses `-1` (art is already jpg/webp).
- Not done: the screenshot step sleeps a fixed 4-7 s per shot (~30 shots, ~3 min). Waiting for a "ready" marker in
  the app log instead would cut most of it.
