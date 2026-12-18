import SwiftUI

enum LiquidGlassStyle {
    case regular
    case prominent
    case clear
    case tinted(Color)

    var tintColor: Color? {
        switch self {
        case .tinted(let color): return color
        case .prominent: return Color.atletAccent.opacity(0.14)
        case .regular, .clear: return nil
        }
    }
}

enum AtletAnimation {
    static func spring(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.82)
    }

    static func snappy(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.86)
    }

    static func gentle(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.25)
    }
}

struct LiquidGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let shape: S
    let style: LiquidGlassStyle
    let interactive: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            nativeGlassView(content: content)
        } else {
            fallbackGlassView(content: content)
        }
        #else
        fallbackGlassView(content: content)
        #endif
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    @ViewBuilder
    private func nativeGlassView(content: Content) -> some View {
        switch style {
        case .tinted(let tint):
            content
                .glassEffect(interactive ? .regular.tint(tint).interactive() : .regular.tint(tint), in: shape)
        case .prominent:
            content
                .glassEffect(interactive ? .regular.tint(Color.atletAccent.opacity(0.18)).interactive() : .regular.tint(Color.atletAccent.opacity(0.18)), in: shape)
        case .clear:
            content
                .glassEffect(interactive ? .clear.interactive() : .clear, in: shape)
        case .regular:
            content
                .glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        }
    }
    #endif

    @ViewBuilder
    private func fallbackGlassView(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let material: Material = {
            switch style {
            case .clear: return .thinMaterial
            case .prominent: return .regularMaterial
            case .regular, .tinted: return .ultraThinMaterial
            }
        }()

        content
            .background {
                ZStack {
                    shape.fill(material)
                    if let tint = style.tintColor {
                        shape.fill(tint.opacity(isDark ? 0.22 : 0.14))
                    } else {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isDark ? 0.08 : 0.42),
                                    Color.white.opacity(isDark ? 0.02 : 0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.30 : 0.72),
                            Color.white.opacity(isDark ? 0.07 : 0.18),
                            Color.clear,
                            Color.white.opacity(isDark ? 0.16 : 0.35)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
            }
            .shadow(
                color: Color.black.opacity(isDark ? 0.42 : 0.10),
                radius: 14,
                x: 0,
                y: 6
            )
    }
}

extension View {
    func atletLiquidGlass<S: InsettableShape>(
        in shape: S,
        style: LiquidGlassStyle = .regular,
        interactive: Bool = false
    ) -> some View {
        modifier(LiquidGlassModifier(shape: shape, style: style, interactive: interactive))
    }

    func atletLiquidGlass(
        style: LiquidGlassStyle = .regular,
        interactive: Bool = false
    ) -> some View {
        atletLiquidGlass(
            in: RoundedRectangle(cornerRadius: AtletMetrics.cardCornerRadius, style: .continuous),
            style: style,
            interactive: interactive
        )
    }
}

struct LiquidGlassButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(AtletAnimation.snappy(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
