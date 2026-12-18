# Install Plugd on iPhone

[Download Plugd.ipa](https://github.com/needIesspage819/plugd/releases/latest/download/Plugd.ipa) · [Latest release and checksums](https://github.com/needIesspage819/plugd/releases/latest)

## First install from Windows

**You need:** an iPhone running iOS 26 or later, a Windows PC, a USB cable that transfers data, and an Apple Account that can be used for development signing. The [iPhone 12 mini supports iOS 26](https://support.apple.com/guide/iphone/iphone-models-compatible-with-ios-26-iphe3fa5df43/26). Check the version actually installed under **Settings → General → About**.

1. On your PC, download [Sideloadly](https://sideloadly.io/) and install the **web versions of iTunes and iCloud** linked in its Windows download instructions. Sideloadly requires these versions, not the Microsoft Store ones.
2. Download **Plugd.ipa** above. Keep it as an IPA; don't extract it or choose **Source code** or **Plugd-Simulator.zip**.
3. Plug the unlocked iPhone into your own PC. Tap **Trust** on the iPhone if asked and enter its passcode there. Confirm the phone appears in iTunes.
4. In Sideloadly, select the iPhone, drag in **Plugd.ipa**, enter your Apple Account, and press **Start**. Complete any account prompts privately in the tool. Keep the default bundle ID and leave the widget extension in place. Turn on **automatic refresh** if you want the PC to handle renewals.
5. After it installs, open Plugd. If prompted for **Developer Mode**, go to **Settings → Privacy & Security → Developer Mode**, enable it, restart, then confirm on the phone. If you see **Untrusted Developer**, go to **Settings → General → VPN & Device Management** and trust only the developer entry for the Apple Account you used.

[Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/) · [Sideloadly setup and troubleshooting](https://sideloadly.io/faq)

## Keep it running without a weekly cable

A free development profile lasts **7 days**. Sideloadly can refresh it before expiry; Plugd itself can't renew signing.

- With USB still connected for initial setup, open **iTunes → iPhone → Summary → Options**, turn on **Sync with this iPhone over Wi-Fi**, and apply the change. Confirm Sideloadly still sees the phone after you disconnect USB. If it doesn't, plug back in and use USB for your next refresh.
- For wireless refresh, leave the Sideloadly background helper running and keep the awake PC and iPhone on the same network. A sleeping or offline PC can't renew the app. See [Sideloadly’s Wi‑Fi instructions](https://sideloadly.io/faq).
- To **update Plugd**, load the new IPA in Sideloadly and install over the existing copy with the **same Apple Account and bundle ID**. Don’t uninstall just to update or renew; deleting the app can delete local data.

## If something goes wrong

| What you see | What to do |
| --- | --- |
| The download won't open on iPhone | The GitHub IPA isn't an Apple-signed direct install. Download it on the PC and open it in Sideloadly. |
| Sideloadly can't see the iPhone | Unlock the phone, try a known data cable or another USB port, confirm the device in iTunes, and accept **Trust** on your own PC if asked. See [Apple’s USB troubleshooting](https://support.apple.com/108643). |
| Developer Mode isn't listed yet | Try the USB install first, then check **Privacy & Security** again. Don't change other security settings. |
| Plugd stopped opening after a few days | The signing profile may have expired. Re-sign over the existing app, using the same account and bundle ID. |
| App opens, but a widget doesn’t follow the theme | The app and widget need a shared App Group. Whether your sideload signer preserves it is unverified. If it doesn't, shared themes or photos may not reach widgets; some widgets can still use a built-in theme selected in widget settings. |
| It still won't install | Check the installed iOS version and the first meaningful Sideloadly error. If reporting it, redact account addresses, codes, and device IDs. |

If your signer says the IPA is corrupt, first download it again from the release. To check the file on Windows, right-click the IPA and choose **Copy as path**, then paste that path after `Get-FileHash -Algorithm SHA256` in PowerShell. Compare the hash against the `sha256:` value listed for **Plugd.ipa** on that exact GitHub release. Uppercase and lowercase hex are equivalent.

If you already use [AltStore Classic on Windows](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows), its own IPA import is an alternative to setting up a second signer. It still needs periodic refresh. Plugd hasn't been verified end to end with that signer or on a physical iPhone in this build.

For a future **phone-only install for testers**, Apple’s [TestFlight](https://developer.apple.com/testflight/) is the straightforward route. It requires a separate, properly signed upload from an eligible [Apple Developer Program member](https://developer.apple.com/programs/enroll/), and external testing can require beta review. Testers use an invitation in TestFlight; they don't need Sideloadly, USB, or Developer Mode. A [TestFlight build expires after 90 days](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/). No TestFlight link is available for this GitHub build.
