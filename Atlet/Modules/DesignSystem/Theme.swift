import SwiftUI

enum AppThemeMode: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "Системная"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Color {
    static let atletBackground = Color(uiColor: .systemGroupedBackground)
    static let atletSurface = Color(uiColor: .secondarySystemGroupedBackground)
    static let atletSecondarySurface = Color(uiColor: .tertiarySystemGroupedBackground)
    static let atletTextPrimary = Color(uiColor: .label)
    static let atletTextSecondary = Color(uiColor: .secondaryLabel)
    static let atletBorder = Color(uiColor: .separator).opacity(0.32)

    // Athletic red-orange accent + status colors
    static let atletAccent = Color("AccentColor")
    static let atletAccentFallback = Color(red: 1.0, green: 0.31, blue: 0.17)
    static let atletSuccess = Color(red: 0.14, green: 0.74, blue: 0.44)
    static let atletWarning = Color(red: 0.96, green: 0.62, blue: 0.14)
    static let atletDanger = Color(red: 0.92, green: 0.23, blue: 0.25)
    static let atletInfo = Color(red: 0.19, green: 0.54, blue: 0.97)
    static let atletMusclePrimary = Color(red: 0.94, green: 0.27, blue: 0.27)
    static let atletMuscleSecondary = Color(red: 0.96, green: 0.62, blue: 0.14)

    static let atletAccentGradient = LinearGradient(
        colors: [
            Color(red: 1.0, green: 0.36, blue: 0.18),
            Color(red: 0.93, green: 0.22, blue: 0.26)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

enum AtletMetrics {
    static let cardCornerRadius: CGFloat = 20
    static let buttonCornerRadius: CGFloat = 15
    static let chipCornerRadius: CGFloat = 12
    static let pillCornerRadius: CGFloat = 28
    static let screenPadding: CGFloat = 16
    static let cardPadding: CGFloat = 15
    static let sectionSpacing: CGFloat = 18
    static let minTouchTarget: CGFloat = 44
    static let floatingTabBarClearance: CGFloat = 86
}
