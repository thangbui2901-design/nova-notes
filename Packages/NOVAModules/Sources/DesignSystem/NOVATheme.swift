import SwiftUI

/// Paper tone preset for handwriting and typed note canvases.
public enum NOVAPaperTone: String, CaseIterable, Identifiable, Codable, Sendable {
    case ivory
    case crispWhite
    case warmSepia
    case midnightSlate

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .ivory: return "Warm Ivory"
        case .crispWhite: return "Crisp White"
        case .warmSepia: return "Study Sepia"
        case .midnightSlate: return "Midnight Slate"
        }
    }

    public var backgroundColor: Color {
        switch self {
        case .ivory: return NOVAColors.paperIvory
        case .crispWhite: return NOVAColors.paperWhite
        case .warmSepia: return NOVAColors.paperSepia
        case .midnightSlate: return NOVAColors.paperSlate
        }
    }

    public var guideLineColor: Color {
        switch self {
        case .midnightSlate: return NOVAColors.paperGuideLineDark
        default: return NOVAColors.paperGuideLineLight
        }
    }

    public var isDarkPaper: Bool {
        self == .midnightSlate
    }
}

/// Environment-injected theme descriptor.
public struct NOVATheme: Sendable, Equatable {
    public var defaultPaperTone: NOVAPaperTone
    public var preferEditorialSerifForReading: Bool
    public var useCompactDensity: Bool

    public init(
        defaultPaperTone: NOVAPaperTone = .ivory,
        preferEditorialSerifForReading: Bool = false,
        useCompactDensity: Bool = false
    ) {
        self.defaultPaperTone = defaultPaperTone
        self.preferEditorialSerifForReading = preferEditorialSerifForReading
        self.useCompactDensity = useCompactDensity
    }

    public static let `default` = NOVATheme()
}

private struct NOVAThemeKey: EnvironmentKey {
    static let defaultValue: NOVATheme = .default
}

public extension EnvironmentValues {
    var novaTheme: NOVATheme {
        get { self[NOVAThemeKey.self] }
        set { self[NOVAThemeKey.self] = newValue }
    }
}
