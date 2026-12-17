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
    static let atletBorder = Color(uiColor: .separator).opacity(0.35)

    // Athletic red-orange accent + status colors
    static let atletAccent = Color("AccentColor")
    static let atletAccentFallback = Color(red: 1.0, green: 0.31, blue: 0.17)
    static let atletSuccess = Color(red: 0.16, green: 0.72, blue: 0.42)
    static let atletWarning = Color(red: 0.96, green: 0.62, blue: 0.14)
    static let atletDanger = Color(red: 0.90, green: 0.24, blue: 0.24)
    static let atletInfo = Color(red: 0.20, green: 0.54, blue: 0.95)
}

enum AtletMetrics {
    static let cardCornerRadius: CGFloat = 16
    static let buttonCornerRadius: CGFloat = 14
    static let chipCornerRadius: CGFloat = 10
    static let screenPadding: CGFloat = 16
    static let cardPadding: CGFloat = 14
    static let sectionSpacing: CGFloat = 18
}
