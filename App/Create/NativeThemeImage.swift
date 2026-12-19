import ImagePlayground
import SwiftUI
import UIKit

enum NativeThemeImage {
    enum Format {
        case square
        case wallpaper

        var requestedSize: CGSize {
            switch self {
            case .square: CGSize(width: 1024, height: 1024)
            case .wallpaper: CGSize(width: 1320, height: 2868)
            }
        }
    }

    enum Outcome {
        case generated(UIImage)
        case cancelled
        case failed
    }
}

extension View {
    /// The caller checks Apple's supportsImagePlayground environment value before presenting.
    @MainActor @ViewBuilder
    func nativeThemeImageSheet(
        isPresented: Binding<Bool>,
        prompt: String,
        format: NativeThemeImage.Format = .square,
        onResult: @escaping (NativeThemeImage.Outcome) -> Void
    ) -> some View {
        let sheet = imagePlaygroundSheet(
            isPresented: isPresented,
            concept: prompt,
            onCompletion: { url in
                // Apple supplies a temporary URL. Decode it before the sheet dismisses.
                guard url.isFileURL, let image = PhotoBank.decode(url, maxPixel: 3072) else {
                    onResult(.failed)
                    return
                }
                onResult(.generated(image))
            },
            onCancellation: { onResult(.cancelled) }
        )
        // Match theme art's stylized look. Do not opt in to third-party providers.
        .imagePlaygroundGenerationStyle(.illustration, in: [.illustration, .sketch, .animation])

        if #available(iOS 26.4, *) {
            sheet.imagePlaygroundOptions(nativeImageOptions(format: format))
        } else {
            sheet
        }
    }

    @available(iOS 26.4, *)
    private func nativeImageOptions(format: NativeThemeImage.Format) -> ImagePlaygroundOptions {
        var options = ImagePlaygroundOptions()
        options.personalization = .disabled
#if compiler(>=6.4) // Xcode 27 ships the SDK containing sizeSpecification.
        if #available(iOS 27.0, *) {
            options.sizeSpecification = .closest(to: format.requestedSize)
        }
#endif
        return options
    }
}
