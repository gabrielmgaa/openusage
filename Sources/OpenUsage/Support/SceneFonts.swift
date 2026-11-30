import AppKit
import CoreText
import SwiftUI

/// Pixelify Sans (SIL Open Font License, `Resources/Fonts/OFL.txt`), used only by the scene header's clock and
/// caption. Registered for the process the first time it is asked for; if that fails the header falls back to
/// the system's monospaced font and the failure is logged.
enum SceneFonts {
    static let family = "Pixelify Sans"

    static let isRegistered: Bool = {
        guard let url = Bundle.openUsageResources.url(forResource: "PixelifySans", withExtension: "ttf", subdirectory: "Fonts") else {
            AppLog.error(.scene, "Pixelify Sans is missing from the resource bundle")
            return false
        }
        var error: Unmanaged<CFError>?
        if CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) { return true }
        let code = error.map { CFErrorGetCode($0.takeRetainedValue()) } ?? 0
        if code == CTFontManagerError.alreadyRegistered.rawValue { return true }
        AppLog.error(.scene, "Pixelify Sans failed to register (CTFontManager error \(code))")
        return false
    }()

    static func font(size: CGFloat, weight: Font.Weight) -> Font {
        isRegistered ? .custom(family, fixedSize: size).weight(weight) : .system(size: size, weight: weight, design: .monospaced)
    }
}
