import SwiftUI

/// 4pt layout grid, corner radius scale, and Apple Pencil / touch ergonomics constants.
public enum NOVASpacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let lg: CGFloat = 24
    public static let xl: CGFloat = 32
    public static let xxl: CGFloat = 48

    /// Apple HIG minimum comfortable touch & Apple Pencil tap target size.
    public static let minimumHitTarget: CGFloat = 44
}

public enum NOVARadius {
    public static let sm: CGFloat = 8
    public static let md: CGFloat = 12
    public static let lg: CGFloat = 16
    public static let xl: CGFloat = 22
    public static let pill: CGFloat = 999
}

public enum NOVAElevation {
    public static let cardShadowColor = Color.black.opacity(0.06)
    public static let cardShadowRadius: CGFloat = 10
    public static let cardShadowY: CGFloat = 4
}
