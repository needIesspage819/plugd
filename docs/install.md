# Install Plugd on iPhone

[Download Plugd.ipa](https://github.com/needIesspage819/plugd/releases/latest/download/Plugd.ipa) · [Latest release and checksums](https://github.com/needIesspage819/plugd/releases/latest)

## First install from Windows

**You need:** an iPhone running iOS 26 or later, a Windows PC, a USB cable that transfers data, and an Apple Account that can be used for development signing. The [iPhone 12 mini supports iOS 26](https://support.apple.com/guide/iphone/iphone-models-compatible-with-ios-26-iphe3fa5df43/26). Check the version actually installed under **Settings → General → About**.

1. On your PC, open [Sideloadly’s Windows download page](https://sideloadly.io/) and use its links for the **web versions of iTunes and iCloud**. If either is the Microsoft Store edition, Sideloadly says to uninstall that edition before installing the web version. Apple Devices can help check USB detection, but it does not replace Sideloadly’s listed requirements.
2. Download **Plugd.ipa** above. Keep it as an IPA; don't extract it or choose **Source code** or **Plugd-Simulator.zip**.
3. Plug the unlocked iPhone into your own PC. Tap **Trust** on the iPhone if asked and enter its passcode there. **Before entering your Apple Account, confirm the phone appears in Sideloadly’s device list.** If it doesn’t, use the USB checks below.
4. In Sideloadly, select the iPhone, drag in **Plugd.ipa**, enter your Apple Account, and press **Start**. Complete any account prompts privately in the tool. Keep the default bundle ID and leave the widget extension in place. Turn on **automatic refresh** if you want the PC to handle renewals.
5. After it installs, open Plugd. If prompted for **Developer Mode**, go to **Settings → Privacy & Security → Developer Mode**, enable it, restart, then confirm on the phone. If you see **Untrusted Developer**, go to **Settings → General → VPN & Device Management** and trust only the developer entry for the Apple Account you used.

[Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/) · [Sideloadly setup and troubleshooting](https://sideloadly.io/faq)

## Keep it running without a weekly cable

A free development profile lasts **7 days**. Sideloadly can refresh it before expiry; Plugd itself can't renew signing.

- With USB still connected, Sideloadly’s documented Windows path is **iTunes → iPhone → Summary → Options → Sync with this iPhone over Wi-Fi**. If Windows shows your phone in Apple Devices instead, Apple’s Wi-Fi sync setting is **Apple Devices → iPhone → General → Show this iPhone when on Wi-Fi → Apply** ([Apple Devices guide](https://support.apple.com/en-in/guide/devices-windows/mchl388b22c3/1.4/windows/10)). This setting alone doesn’t prove Sideloadly can connect. With the iPhone screen on and both devices on the same network, unplug USB and check that Sideloadly still lists the phone. Otherwise use USB for refresh.
- For wireless refresh, leave the Sideloadly background helper running and keep the awake PC and iPhone on the same network. A sleeping or offline PC can't renew the app. See [Sideloadly’s Wi‑Fi instructions](https://sideloadly.io/faq).
- To **update Plugd**, load the new IPA and install over the existing copy with the **same Apple Account and the same bundle ID used for the original install**. If you already use automatic refresh, leave it enabled on this update so Sideloadly tracks the new IPA. Don’t uninstall just to update or renew; deleting the app can delete local data.

## Windows USB checks: phone missing in Sideloadly

1. **Neither Apple Devices nor iTunes (if it manages your phone) shows it:** unlock the iPhone, try a known data cable and another USB port, and check the Trust prompt. Start with [Apple’s USB troubleshooting](https://support.apple.com/en-us/108643). Charging alone doesn’t prove the cable carries data.
2. **Apple Devices or iTunes shows it, but Sideloadly doesn’t:** USB connection is visible to Windows. Check that you used Sideloadly’s web iTunes/iCloud links, reinstall those versions if needed, and reboot the PC as directed by [Sideloadly’s FAQ](https://sideloadly.io/faq). If iTunes specifically says **Apple Mobile Device Service is not started**, use [Apple’s service restart guide](https://support.apple.com/en-us/102347).
3. **Sideloadly shows it, but Start or first launch fails:** keep the USB setup as is. Check that the phone runs iOS 26 or later, you chose the device IPA, and you followed any developer prompt. Use the first actual error below rather than reinstalling drivers.

## If something else goes wrong

| What you see | What to do |
| --- | --- |
| The download won't open on iPhone | The GitHub IPA isn't an Apple-signed direct install. Download it on the PC and open it in Sideloadly. |
| Developer Mode isn’t listed yet | iOS may hide it until pairing has started. Try the USB install, then recheck **Settings → Privacy & Security**. If asked to restart, unlock and confirm Developer Mode afterward. If it’s still missing, record the iOS message rather than changing other security settings. |
| Plugd stopped opening after a few days | The signing profile may have expired. Re-sign over the existing app, using the same account and bundle ID. |
| App opens, but a widget doesn’t follow the theme | The app and widget need a shared App Group. Whether the group is preserved depends on your sideload signer and signing settings. If it doesn't, shared themes or photos may not reach widgets; some widgets can still use a built-in theme selected in widget settings. |
| It still won't install | Check the installed iOS version and the first meaningful Sideloadly error. If reporting it, redact account addresses, codes, and device IDs. |

If Sideloadly says the IPA is corrupt, use **Copy as path** on the downloaded file and paste its quoted path after `Get-FileHash -Algorithm SHA256 -LiteralPath` in PowerShell. Compare **Hash** with the `sha256:` value for **Plugd.ipa** on the exact release you downloaded, ignoring letter case. On mismatch, download that IPA again before signing it.

If you already use [AltStore Classic on Windows](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows), its own IPA import is an alternative to setting up a second signer. It still needs periodic refresh. That alternative signer hasn't been verified end to end. A physical iPhone 18 Pro Max has run the Sideloadly build.

For a future **phone-only install for testers**, Apple’s [TestFlight](https://developer.apple.com/testflight/) is the straightforward route. It requires a separate, properly signed upload from an eligible [Apple Developer Program member](https://developer.apple.com/programs/enroll/), and external testing can require beta review. Testers use an invitation in TestFlight; they don't need Sideloadly, USB, or Developer Mode. A [TestFlight build expires after 90 days](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/). No TestFlight link is available for this GitHub build.
