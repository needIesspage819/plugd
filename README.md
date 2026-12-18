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

In **Icons**, pick apps and build the pack, then choose **Open icon download**. Allow the download in your browser. Within 8 minutes, go to **Settings > Profile Downloaded**, tap **Install**, and follow the prompts. If the row is missing, reopen the download. [Apple's profile installation guide](https://support.apple.com/en-us/102400) explains the time limit and device restrictions.

The pack adds shortcuts, not replacement apps. Use **Remove from Home Screen**, not **Delete App**, if you want to keep the original in App Library. To remove a previous pack, open **Settings > General > VPN & Device Management**, select its **Plugd** icon profile, and remove that profile. Your apps and their data stay installed.

## Automations (Shortcuts)

In Shortcuts, [create a personal automation](https://support.apple.com/guide/shortcuts/create-a-new-personal-automation-apdfbdbd7123/9.0/ios/26). Choose the trigger, select **Run Immediately**, tap **Next**, then start with a blank automation to add actions. If you already have an automation for that trigger, you can edit it instead.

- **Charging screen only:** **Charger → Is Connected**, then **Show Charging Screen** (under Plugd). If you also swap wallpaper, add **Show Charging Screen** last. Test while your iPhone is unlocked; this opens Plugd rather than changing the Lock Screen.
- **Charging wallpaper:** **Charger → Is Connected**, add **Plugd Plugged In**, then **Set Wallpaper** using its image. For **Is Disconnected**, use **Plugd Unplugged**, then **Set Wallpaper** using that image. Turn off **Show Preview** in both wallpaper actions. Leave the timer options on if you also want the Lock Screen charge timer.
- **Charge timer only:** Use Plugd’s **Start Charge Timer** on **Is Connected** and **End Charge Timer** on **Is Disconnected**. No wallpaper action needed.
- **Theme schedule:** **Time of Day**, then **Set Plugd Theme**. This changes the in-app theme. Add **Set Wallpaper** using the returned image if you want the phone wallpaper to change too.

## Share a theme

Theme > share button sends a `plugd://theme?...` link. Open it on another iPhone with Plugd to add the theme.

## Builds

Push to `main` builds and takes screenshots. Add `[release]` to the commit message to publish a new release.
