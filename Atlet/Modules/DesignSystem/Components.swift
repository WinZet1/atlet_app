import SwiftUI

struct AtletCard<Content: View>: View {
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
                    .strokeBorder(Color.atletBorder, lineWidth: 0.6)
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
            HapticManager.shared.impact(.medium)
            action()
        } label: {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.body.weight(.semibold))
                }
                Text(title)
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .padding(.horizontal, 16)
            .background(isDisabled ? tint.opacity(0.45) : tint)
            .clipShape(RoundedRectangle(cornerRadius: AtletMetrics.buttonCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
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
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.subheadline.weight(.semibold))
                }
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .padding(.horizontal, 14)
            .background(tint.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: AtletMetrics.buttonCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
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
        AtletCard(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(accent)
                    }
                    Text(title)
                        .font(.caption)
                        .foregroundStyle(Color.atletTextSecondary)
                        .lineLimit(1)
                }
                Text(value)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.atletTextPrimary)
                    .minimumScaleFactor(0.75)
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
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? .white : Color.atletTextPrimary)
            .background(isSelected ? Color.atletAccent : Color.atletSurface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : Color.atletBorder, lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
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
                Button(actionTitle, action: action)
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
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(kind.color.opacity(0.28), lineWidth: 0.7)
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
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(Color.atletTextSecondary)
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
