import SwiftUI

/// Supported paper ruling patterns rendered natively via SwiftUI Canvas.
public enum NOVAPaperPattern: String, CaseIterable, Identifiable, Codable, Sendable {
    case blank
    case ruled
    case grid
    case dotted
    case cornell

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .blank: return "Blank"
        case .ruled: return "Ruled"
        case .grid: return "Square Grid"
        case .dotted: return "Dot Grid"
        case .cornell: return "Cornell Notes"
        }
    }
}

/// High-DPI vector paper canvas renderer for handwriting, typed notes, and template previews.
public struct PaperCanvasBackground: View {
    private let pattern: NOVAPaperPattern
    private let tone: NOVAPaperTone
    private let lineSpacing: CGFloat

    public init(
        pattern: NOVAPaperPattern = .ruled,
        tone: NOVAPaperTone = .ivory,
        lineSpacing: CGFloat = 28
    ) {
        self.pattern = pattern
        self.tone = tone
        self.lineSpacing = max(12, lineSpacing)
    }

    public var body: some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(tone.backgroundColor)
            )

            let strokeColor = tone.guideLineColor

            switch pattern {
            case .blank:
                break

            case .ruled:
                drawHorizontalRules(context: &context, size: size, startY: lineSpacing * 2, endY: size.height, color: strokeColor)
                var margin = Path()
                let marginX = min(72, size.width * 0.14)
                margin.move(to: CGPoint(x: marginX, y: 0))
                margin.addLine(to: CGPoint(x: marginX, y: size.height))
                context.stroke(margin, with: .color(NOVAColors.paperMarginRule), lineWidth: 1)

            case .grid:
                var gridPath = Path()
                var x: CGFloat = lineSpacing
                while x < size.width {
                    gridPath.move(to: CGPoint(x: x, y: 0))
                    gridPath.addLine(to: CGPoint(x: x, y: size.height))
                    x += lineSpacing
                }
                var y: CGFloat = lineSpacing
                while y < size.height {
                    gridPath.move(to: CGPoint(x: 0, y: y))
                    gridPath.addLine(to: CGPoint(x: size.width, y: y))
                    y += lineSpacing
                }
                context.stroke(gridPath, with: .color(strokeColor), lineWidth: 0.75)

            case .dotted:
                let dotRadius: CGFloat = 1.35
                var y: CGFloat = lineSpacing
                while y < size.height {
                    var x: CGFloat = lineSpacing
                    while x < size.width {
                        let rect = CGRect(x: x - dotRadius, y: y - dotRadius, width: dotRadius * 2, height: dotRadius * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(strokeColor.opacity(0.9)))
                        x += lineSpacing
                    }
                    y += lineSpacing
                }

            case .cornell:
                let headerY = size.height * 0.14
                let footerY = size.height * 0.82
                let cueColumnX = size.width * 0.28

                drawHorizontalRules(
                    context: &context,
                    size: size,
                    startY: headerY + lineSpacing,
                    endY: footerY,
                    startX: cueColumnX,
                    color: strokeColor
                )

                var dividers = Path()
                dividers.move(to: CGPoint(x: 0, y: headerY))
                dividers.addLine(to: CGPoint(x: size.width, y: headerY))
                dividers.move(to: CGPoint(x: 0, y: footerY))
                dividers.addLine(to: CGPoint(x: size.width, y: footerY))
                dividers.move(to: CGPoint(x: cueColumnX, y: headerY))
                dividers.addLine(to: CGPoint(x: cueColumnX, y: footerY))
                context.stroke(dividers, with: .color(NOVAColors.paperMarginRule), lineWidth: 1.25)
            }
        }
    }

    private func drawHorizontalRules(
        context: inout GraphicsContext,
        size: CGSize,
        startY: CGFloat,
        endY: CGFloat,
        startX: CGFloat = 0,
        color: Color
    ) {
        var path = Path()
        var y = startY
        while y < endY {
            path.move(to: CGPoint(x: startX, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
            y += lineSpacing
        }
        context.stroke(path, with: .color(color), lineWidth: 0.8)
    }
}
