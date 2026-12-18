import SwiftUI

struct AtletCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    private let padding: CGFloat
    private let content: Content

    init(padding: CGFloat = AtletMetrics.cardPadding, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.atletSurface)
            .clipShape(RoundedRectangle(cornerRadius: AtletMetrics.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AtletMetrics.cardCornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.14 : 0.7),
                                Color.atletBorder
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.05),
                radius: 10,
                x: 0,
                y: 4
            )
    }
}

struct AtletPrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color = .atletAccent
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button {
            HapticManager.shared.primaryButton()
            action()
        } label: {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.body.weight(.semibold))
                }
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .padding(.horizontal, 16)
            .background(
                LinearGradient(
                    colors: isDisabled
                        ? [tint.opacity(0.45), tint.opacity(0.45)]
                        : [tint, tint.opacity(0.85)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: AtletMetrics.buttonCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AtletMetrics.buttonCornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(isDisabled ? 0 : 0.26), lineWidth: 0.8)
            )
            .shadow(color: isDisabled ? .clear : tint.opacity(0.28), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(LiquidGlassButtonStyle())
        .disabled(isDisabled)
        .accessibilityLabel(title)
    }
}

struct AtletSecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color = .atletAccent
    let action: () -> Void

    var body: some View {
        Button {
            HapticManager.shared.selection()
            action()
        } label: {
            HStack(spacing: 7) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.subheadline.weight(.semibold))
                }
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(minHeight: AtletMetrics.minTouchTarget)
            .padding(.horizontal, 12)
            .background(tint.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: AtletMetrics.buttonCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AtletMetrics.buttonCornerRadius, style: .continuous)
                    .strokeBorder(tint.opacity(0.24), lineWidth: 0.7)
            )
        }
        .buttonStyle(LiquidGlassButtonStyle())
        .accessibilityLabel(title)
    }
}

struct MetricTile: View {
    let title: String
    let value: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    var accent: Color = .atletAccent

    var body: some View {
        AtletCard(padding: 13) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(accent)
                            .frame(width: 24, height: 24)
                            .background(accent.opacity(0.14))
                            .clipShape(Circle())
                    }
                    Text(title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.atletTextSecondary)
                        .lineLimit(1)
                }
                Text(value)
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(Color.atletTextPrimary)
                    .minimumScaleFactor(0.72)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(Color.atletTextSecondary)
                        .lineLimit(2)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button {
            HapticManager.shared.selection()
            action()
        } label: {
            HStack(spacing: 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.caption.weight(.semibold))
                }
                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? .white : Color.atletTextPrimary)
            .background(isSelected ? Color.atletAccent : Color.atletSurface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.white.opacity(0.25) : Color.atletBorder, lineWidth: 0.75)
            )
        }
        .buttonStyle(LiquidGlassButtonStyle(scale: 0.96))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct SectionHeaderView: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.atletTextPrimary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle) {
                    HapticManager.shared.selection()
                    action()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.atletAccent)
            }
        }
    }
}

struct InlineBannerView: View {
    enum Kind {
        case info, warning, success

        var color: Color {
            switch self {
            case .info: return .atletInfo
            case .warning: return .atletWarning
            case .success: return .atletSuccess
            }
        }

        var defaultIcon: String {
            switch self {
            case .info: return "info.circle.fill"
            case .warning: return "exclamationmark.triangle.fill"
            case .success: return "checkmark.circle.fill"
            }
        }
    }

    let kind: Kind
    let title: String
    let message: String
    var icon: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon ?? kind.defaultIcon)
                .font(.body.weight(.semibold))
                .foregroundStyle(kind.color)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.atletTextPrimary)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(kind.color.opacity(0.11))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(kind.color.opacity(0.28), lineWidth: 0.75)
        )
    }
}

struct EmptyStateCard: View {
    let title: String
    let message: String
    var systemImage: String = "tray"
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        AtletCard {
            VStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 36, weight: .medium))
                    .foregroundStyle(Color.atletAccent.opacity(0.85))
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.atletTextPrimary)
                    .multilineTextAlignment(.center)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Color.atletTextSecondary)
                    .multilineTextAlignment(.center)
                if let actionTitle, let action {
                    AtletSecondaryButton(title: actionTitle, action: action)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }
}

struct MacroProgressRingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let progress: Double
    let centerTitle: String
    let centerSubtitle: String
    var tint: Color = .atletAccent
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1.0, max(0.0, progress)))
                .stroke(
                    LinearGradient(
                        colors: [tint, tint.opacity(0.75)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(AtletAnimation.spring(reduceMotion: reduceMotion), value: progress)

            VStack(spacing: 1) {
                Text(centerTitle)
                    .font(.headline.weight(.bold).monospacedDigit())
                    .foregroundStyle(Color.atletTextPrimary)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text(centerSubtitle)
                    .font(.caption2)
                    .foregroundStyle(Color.atletTextSecondary)
                    .lineLimit(1)
            }
            .padding(lineWidth + 4)
        }
    }
}
