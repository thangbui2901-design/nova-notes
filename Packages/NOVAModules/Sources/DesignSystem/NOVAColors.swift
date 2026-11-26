import SwiftUI
import AppCore
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Distinct NOVA Notes color language: warm academic paper & crisp obsidian ink,
/// paired with Cobalt focus accents and Iris AI-attribution tones.
public enum NOVAColors {
    // MARK: - Surfaces
    public static let canvasBackground = adaptiveColor(light: 0xFAF8F4, dark: 0x111318)
    public static let elevatedSurface = adaptiveColor(light: 0xFFFFFF, dark: 0x1A1D24)
    public static let secondarySurface = adaptiveColor(light: 0xF2EFE9, dark: 0x222630)
    public static let hairlineBorder = adaptiveColor(light: 0xE5E0D8, dark: 0x2E3340)

    // MARK: - Typography
    public static let inkPrimary = adaptiveColor(light: 0x171923, dark: 0xF2F4F8)
    public static let inkSecondary = adaptiveColor(light: 0x596173, dark: 0xA0A8B8)
    public static let inkTertiary = adaptiveColor(light: 0x8A92A3, dark: 0x6F7788)

    // MARK: - Brand & Semantic Accents
    /// Signature NOVA Cobalt for primary interactive controls and focus states.
    public static let primaryAccent = adaptiveColor(light: 0x2563EB, dark: 0x4F83F1)
    /// Dedicated NOVA Iris used exclusively to distinguish AI-generated content from user-authored notes.
    public static let aiAccent = adaptiveColor(light: 0x6366F1, dark: 0x818CF8)
    public static let aiSurfaceTint = adaptiveColor(light: 0xEEF2FF, dark: 0x1E2038)

    public static let masterySage = adaptiveColor(light: 0x15803D, dark: 0x4ADE80)
    public static let reviewAmber = adaptiveColor(light: 0xB45309, dark: 0xFBBF24)
    public static let urgentCoral = adaptiveColor(light: 0xDC2626, dark: 0xF87171)
    public static let focusTeal = adaptiveColor(light: 0x0F766E, dark: 0x2DD4BF)

    // MARK: - Paper Canvas Surfaces
    public static let paperIvory = Color(hex: "#FCFBF7")
    public static let paperWhite = Color(hex: "#FFFFFF")
    public static let paperSepia = Color(hex: "#F5EEDB")
    public static let paperSlate = Color(hex: "#1C1F26")
    public static let paperGuideLineLight = Color(hex: "#D7DFEA")
    public static let paperGuideLineDark = Color(hex: "#2E3545")
    public static let paperMarginRule = Color(hex: "#E58B8B").opacity(0.65)

    // MARK: - Curated Subject Swatches
    public static let subjectSwatches: [(name: String, hex: String)] = [
        ("Cobalt", "#2563EB"),
        ("Emerald", "#059669"),
        ("Amber", "#D97706"),
        ("Crimson", "#DC2626"),
        ("Indigo", "#4F46E5"),
        ("Teal", "#0D9488"),
        ("Plum", "#9333EA"),
        ("Slate", "#475569")
    ]

    public static func adaptiveColor(light: UInt32, dark: UInt32) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light)
        })
        #elseif canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark ? NSColor(rgb: dark) : NSColor(rgb: light)
        })
        #else
        return Color(rgb: light)
        #endif
    }
}

public extension Color {
    init(rgb: UInt32, opacity: Double = 1.0) {
        let r = Double((rgb >> 16) & 0xFF) / 255.0
        let g = Double((rgb >> 8) & 0xFF) / 255.0
        let b = Double(rgb & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }

    init(hex: String, fallback: UInt32 = 0x2563EB) {
        let normalized = HexColorValidator.normalizedHex(hex)
        let hexDigits = String(normalized.dropFirst())
        if let value = UInt32(hexDigits, radix: 16) {
            self.init(rgb: value)
        } else {
            self.init(rgb: fallback)
        }
    }
}

#if canImport(UIKit)
private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}
#elseif canImport(AppKit)
private extension NSColor {
    convenience init(rgb: UInt32) {
        self.init(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}
#endif
