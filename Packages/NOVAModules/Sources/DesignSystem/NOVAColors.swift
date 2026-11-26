import SwiftUI
import AppCore
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// NOVA Notes V2 visual identity: Soft Lavender-Violet & Clean Paper Light Mode,
/// paired with Deep Indigo-Obsidian Dark Mode.
public enum NOVAColors {
    // MARK: - Surfaces
    public static let canvasBackground = adaptiveColor(light: 0xF6F5FC, dark: 0x11121B)
    public static let elevatedSurface = adaptiveColor(light: 0xFFFFFF, dark: 0x1B1D2B)
    public static let secondarySurface = adaptiveColor(light: 0xEEEBFF, dark: 0x25283C)
    public static let sidebarSurface = adaptiveColor(light: 0xF3F1FC, dark: 0x151622)
    public static let hairlineBorder = adaptiveColor(light: 0xE6E2F6, dark: 0x2F334B)

    // MARK: - Typography
    public static let inkPrimary = adaptiveColor(light: 0x1E1B3A, dark: 0xF3F2FA)
    public static let inkSecondary = adaptiveColor(light: 0x676484, dark: 0xA6A3C2)
    public static let inkTertiary = adaptiveColor(light: 0x9592B0, dark: 0x747194)

    // MARK: - Brand & Semantic Accents
    /// Signature NOVA Violet-Indigo matching the app logo and primary CTA buttons.
    public static let primaryAccent = adaptiveColor(light: 0x6C5CE7, dark: 0x8B7DF8)
    public static let primaryAccentDeep = adaptiveColor(light: 0x5241D9, dark: 0x6C5CE7)
    /// Dedicated NOVA Iris/Magenta-Violet tint distinguishing AI-generated content from user notes.
    public static let aiAccent = adaptiveColor(light: 0x7C3AED, dark: 0xA78BFA)
    public static let aiSurfaceTint = adaptiveColor(light: 0xF1EBFF, dark: 0x241D3D)

    public static let masterySage = adaptiveColor(light: 0x16A34A, dark: 0x4ADE80)
    public static let reviewAmber = adaptiveColor(light: 0xD97706, dark: 0xFBBF24)
    public static let urgentCoral = adaptiveColor(light: 0xEF4444, dark: 0xF87171)
    public static let focusTeal = adaptiveColor(light: 0x0EA5E9, dark: 0x38BDF8)

    // MARK: - Pastel Folder & Card Tints (from NOVA Notes Design Spec)
    public static let pastelSky = adaptiveColor(light: 0xE5F3FF, dark: 0x1A2C3E)
    public static let pastelHoney = adaptiveColor(light: 0xFFF3D6, dark: 0x382D19)
    public static let pastelRose = adaptiveColor(light: 0xFDE7F3, dark: 0x3A1E2F)
    public static let pastelMint = adaptiveColor(light: 0xE3F9EE, dark: 0x193628)
    public static let pastelLavender = adaptiveColor(light: 0xEFEAFF, dark: 0x272042)
    public static let pastelLime = adaptiveColor(light: 0xEEFBE0, dark: 0x26351A)

    public static var primaryGradient: LinearGradient {
        LinearGradient(
            colors: [primaryAccent, primaryAccentDeep],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static var bannerGradient: LinearGradient {
        LinearGradient(
            colors: [pastelLavender, pastelSky.opacity(0.85)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - Paper Canvas Surfaces
    public static let paperIvory = Color(hex: "#FCFBF7")
    public static let paperWhite = Color(hex: "#FFFFFF")
    public static let paperSepia = Color(hex: "#F6EFE0")
    public static let paperSlate = Color(hex: "#1C1F2B")
    public static let paperGuideLineLight = Color(hex: "#DCE3F2")
    public static let paperGuideLineDark = Color(hex: "#2E344B")
    public static let paperMarginRule = Color(hex: "#F08CA0").opacity(0.60)

    // MARK: - Curated Subject Swatches
    public static let subjectSwatches: [(name: String, hex: String)] = [
        ("Sky Blue", "#3B82F6"),
        ("Honey Amber", "#F59E0B"),
        ("Rose Pink", "#EC4899"),
        ("Mint Green", "#10B981"),
        ("NOVA Violet", "#6C5CE7"),
        ("Teal", "#06B6D4"),
        ("Coral Red", "#EF4444"),
        ("Leaf Lime", "#84CC16")
    ]

    /// Drawing & highlighter quick-pick color dots matching the design palette.
    public static let inkPaletteHexes: [String] = [
        "#1E1B3A", "#3B82F6", "#EF4444", "#F59E0B", "#10B981", "#8B5CF6", "#EC4899"
    ]

    /// Returns a soft pastel card surface derived from any subject/folder hex color.
    public static func pastelSurface(for hex: String) -> Color {
        switch HexColorValidator.normalizedHex(hex) {
        case "#3B82F6", "#2563EB", "#06B6D4", "#0D9488": return pastelSky
        case "#F59E0B", "#D97706": return pastelHoney
        case "#EC4899", "#EF4444", "#DC2626": return pastelRose
        case "#10B981", "#059669": return pastelMint
        case "#84CC16": return pastelLime
        default: return pastelLavender
        }
    }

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

    init(hex: String, fallback: UInt32 = 0x6C5CE7) {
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
