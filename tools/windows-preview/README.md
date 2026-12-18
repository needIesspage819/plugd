# Plugd Windows Preview

Plugd Windows Preview is a Windows x64 screenshot viewer with three iPhone frames. **Visual QA only, not an iOS emulator.** It cannot run an IPA or Xcode project, install Plugd, or control an iPhone.

## Open the Windows build

Look for the separate `windows-preview-v0.1.0` companion tag in [Plugd’s GitHub releases](https://github.com/needIesspage819/plugd/releases). When available, download the portable `PlugdPreview.exe`, not the iOS IPA or source archive. You don’t need an Apple Account, purchase, signing, or USB connection.

The EXE is unsigned. [Windows SmartScreen](https://learn.microsoft.com/windows/apps/package-and-deploy/smartscreen-reputation) may flag it as unrecognized. Verify the GitHub release source and compare the SHA-256 if the release supplies one. If you can’t verify it or Windows blocks it, leave protection on and don’t run it.

## Try this: did the Lock Screen get harder to read?

1. Set **Device frame** to **iPhone 12 mini**. Choose **Soundings / Lock (alternate)** under **Reference capture**. Use **Copy source link** to save the baseline’s CI run.
2. Set **Preview zoom** to **Fit** and turn on **Safe-area guides**. Inspect where the clock and date meet the art. The guides are approximate, not measurements from iOS.
3. Save a PNG or JPEG of the same in-app view from your new Mac CI screenshot artifact. Select **Open PNG/JPEG…** or press **Ctrl+O** to open it. Use **Reference capture** to switch between the baseline and **Imported image**. Compare at the same device, theme, screen, variant, and zoom. Include both captures and their build or CI run when reporting a difference.

You can also open a screenshot copied off your iPhone. An actual iOS Lock Screen screenshot is separate evidence, not a direct before/after for the in-app Lock mock.

## Frame sizes

| Device | Portrait pixels |
| --- | ---: |
| [iPhone 12 mini](https://support.apple.com/en-us/111877) | 1080 × 2340 |
| [iPhone 18 Pro](https://www.apple.com/iphone-18-pro/specs/) | 1206 × 2622 |
| [iPhone 18 Pro Max](https://www.apple.com/iphone-18-pro/specs/) | 1320 × 2868 |

Changing the frame doesn’t change where an image was captured. Aspect ratio is preserved; mismatched images may have blank margins. Bundled Home and Lock images are Plugd’s in-app mocks, and charging images are recorded demos.

Use **Mac CI** to render a new build or test gestures, accessibility and navigation. Use a **physical iPhone** to verify sideloading, widget placement and sync, wallpaper or Live Photo behavior, and actual charging.
