# Plugd

Customize your iPhone with matching wallpapers, app icons, widgets, and charging screens. Start with **Signal Coast** for a lantern-lit shoreline or **Kiln Court** for sunlit pottery, or make a theme from your own photos.

**Put on my phone** applies the in-app theme and walks you through the parts iOS requires you to finish yourself, such as setting a wallpaper, placing widgets, or installing an icon profile.

Works on iOS 26 and newer.

<p>
<img src="docs/shots/home__tokyoNeon.jpg" width="200">
<img src="docs/shots/themes__tokyoNeon.jpg" width="200">
<img src="docs/shots/icons__tokyoNeon.jpg" width="200">
<img src="docs/shots/charging__tokyoNeon.jpg" width="200">
</p>

Screenshots in `docs/shots` are taken by the GitHub build on every push.

## Install on iPhone from Windows

**[Download Plugd.ipa](https://github.com/needIesspage819/plugd/releases/latest/download/Plugd.ipa)** · **[Windows setup and troubleshooting](docs/install.md)**

Use [Sideloadly](https://sideloadly.io/) on your PC and connect an iPhone running iOS 26 or later. You need USB for the first setup; after Wi-Fi sync is configured, Sideloadly can renew a free seven-day install while the computer is on. The IPA does not install directly from Safari.

## Themed icons

Every stock theme has its own icon look: real app logos in the theme's material (gold, neon, fairy lights, candy stripes, pixel blocks, comic, ice and more), its own photo widgets and its own home layout.

Icons tab > pick apps > **Build icon pack** > **Install with Safari** > Settings > **Profile Downloaded** > Install. Move the real apps to the App Library. Remove them all at once in Settings > General > VPN & Device Management.

## Automations (Shortcuts)

- **Charging screen on plug-in:** Automation > Charger > Is Connected > Run Immediately > *Show Charging Screen*.
- **Charging wallpaper:** same trigger > *Get Wallpaper (Charging)* > *Set Wallpaper*. Second automation for Is Disconnected with Normal.
- **Theme schedule:** Time of Day > *Set Plugd Theme*.

## Share a theme

Theme > share button sends a `plugd://theme?...` link. Open it on another iPhone with Plugd to add the theme.

## Builds

Push to `main` builds and takes advisory screenshots. A `[release]` commit (or a manual run on `main`) publishes only after the device archive and its app/widget App Group metadata, the exact simulator package on an iPhone 12 mini simulator, and the Photos retry test pass. The workflow stores the source SHA, package hashes, and checked render frames under **release-preflight**. Run it with **preflight_only** enabled to test a branch without publishing or committing screenshots.

This is a focused smoke check, not full visual sign-off or a physical iPhone install. For changes that affect broad theme rendering or the catalog (shared wallpaper, Home preview, Lock Screen, icons, or charging code), finish and review a **full-catalog** pass on the exact candidate SHA before requesting release. Check Home, Lock Screen, and charging for each theme, and any other surfaces affected by the change.
