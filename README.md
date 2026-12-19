# Plugd

Customize your iPhone with matching wallpapers, widgets, and charging screens. Start with **Signal Coast** for a lantern-lit shoreline or **Kiln Court** for sunlit pottery, or make a theme from your own photos.

Pick a theme in Plugd. It can update Plugd widgets already on your phone without a shortcut. Add a widget once through iOS, and set your wallpaper from the image you save. Neither step requires an icon profile.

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

## Keep your real app icons

To make your existing apps match without duplicates, hold an empty spot on your Home Screen and choose **Edit → Customize → Clear** or **Tinted**. The apps stay in place and open normally. [Apple's Home Screen guide](https://support.apple.com/guide/iphone/customize-apps-and-widgets-on-the-home-screen-iph385473442/ios)

The optional **Icons** tab creates separate launchers for only the apps you select. They don't replace the originals, retain their badges, or guarantee a direct launch without a browser prompt. To remove an older pack, open **Settings → General → VPN & Device Management** and remove only the matching **Plugd · [theme] icons** profile. Leave the developer trust entry and your actual apps alone. [Apple's profile guide](https://support.apple.com/guide/iphone/install-or-remove-configuration-profiles-iph6c493b19/ios)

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
