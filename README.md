# Plugd

Your own phone customizer for iPhone: 82 themes with real wallpapers (real photos and AI-made art), 3D icons for 1,000 apps, themes made from your own photos, live screens you can save as Live Photos, home layouts with photo and clock widgets, a one-tap "Put on my phone" flow, a charging screen, a live charge countdown on the Lock Screen, widgets and a Control Center button.

Works on iOS 26 and newer.

<p>
<img src="docs/shots/home__tokyoNeon.jpg" width="200">
<img src="docs/shots/themes__tokyoNeon.jpg" width="200">
<img src="docs/shots/icons__tokyoNeon.jpg" width="200">
<img src="docs/shots/charging__tokyoNeon.jpg" width="200">
</p>

Screenshots in `docs/shots` are taken by the GitHub build on every push.

## Get the app (Windows, no Mac)

1. Open **Releases** and download the newest `Plugd.ipa`.
2. On your PC, install **iTunes** (from apple.com, not the Microsoft Store) and **Sideloadly** (sideloadly.io).
3. Plug the iPhone in and tap **Trust**.
4. Open Sideloadly, drag `Plugd.ipa` in, type your Apple ID, press **Start**.
5. iPhone: **Settings > Privacy & Security > Developer Mode** on. Restart, confirm.
6. If it won't open: **Settings > General > VPN & Device Management** > your Apple ID > **Trust**.

Widgets and the Lock Screen charge countdown follow your current theme (and your photo themes) through an App Group
(`group.com.plugd.app`). The IPA carries it ad-hoc signed; Sideloadly is expected to re-register app groups on your
Apple ID like other sideload tools do, but that is **unverified** (its site doesn't say). If it drops the group,
nothing breaks: widgets just show the default theme unless you pick one in the widget's settings.

Free Apple ID: re-sign every 7 days. Plugd's Home tab shows the days left and can remind you.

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

Push to `main` builds and takes screenshots. Add `[release]` to the commit message to publish a new release.
