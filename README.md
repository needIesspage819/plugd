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

## Create your own theme

In **Create (+)**, describe a wallpaper or choose a photo. On a supported iPhone, Plugd opens Apple’s **Image Playground** to generate the artwork. Review the result before bringing it into the theme editor. Adjust the crop, preview the palette, name it, and choose when to apply it. Creating artwork doesn’t install any icons or change iOS wallpaper.

In **Icons**, edit or add a custom app to generate artwork for its shortcut. That changes only artwork you save in Plugd, not the installed app or the target it opens.

Apple Intelligence and Image Playground availability depend on device and settings. On iOS 27, Apple’s generator requires connectivity and can have usage limits. Plugd doesn’t require a Plugd account, API key, or Siri AI beta. If image generation isn’t available, you can still bring your own photo. [Apple’s Image Playground guide](https://support.apple.com/guide/iphone/create-original-images-with-image-playground-iph0063238b5/ios)

## Keep your real app icons

To make your existing apps match without duplicates, hold an empty spot on your Home Screen and choose **Edit → Customize → Clear** or **Tinted**. The apps stay in place and open normally. [Apple's Home Screen guide](https://support.apple.com/guide/iphone/customize-apps-and-widgets-on-the-home-screen-iph385473442/ios)

For custom artwork without Safari, export a selected image in **Icons**, then in Apple Shortcuts add **Open App** and pick the installed app. Choose **Add to Home Screen** and use the exported image. This is a separate shortcut, not a replacement for the app icon; it does not carry the original app badge. iOS may show a shortcut banner. [Apple’s shortcut icon guide](https://support.apple.com/guide/shortcuts/apd735880972/ios)

Optional browser-based icon profiles add separate launchers and may show a browser prompt. To remove an older pack, open **Settings → General → VPN & Device Management** and remove only the matching **Plugd · [theme] icons** profile. Leave the developer trust entry and your actual apps alone. [Apple's profile guide](https://support.apple.com/guide/iphone/install-or-remove-configuration-profiles-iph6c493b19/ios)

## Keep a way back

Experiment on a separate page. Hide, rather than delete, your original page using the page dots, so unchecking or checking the page does not move its apps. If you hide just one original icon, choose **Remove App → Remove from Home Screen**, not **Delete App**. [Apple's Home Screen and App Library guide](https://support.apple.com/en-us/108324)

An in-app checkpoint saves Plugd choices, not iOS icon positions, widgets, shortcuts, or wallpaper. Keep your original page to preserve its positions. [Apple's device backup](https://support.apple.com/en-us/108770) includes the layout, but a full restore is not a theme switch.

## Charging card on the Lock Screen

In **Charge**, the Live Activity icon is separate from the full-screen charging animation. The card uses iOS’s latest battery reading available to Plugd; it may be a little behind the status bar while the app is in the background. Opening Plugd refreshes from the reading iOS supplies.

When Plugd sees a disconnect, it removes the card instead of leaving an unplugged card above the next session. If a card from an older version is still on the Lock Screen, you can swipe it away. For automatically noticing a connection while Plugd is closed, use the optional Charger automation below.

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
