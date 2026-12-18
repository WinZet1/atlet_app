import SwiftUI

enum AtletTabItem: Int, CaseIterable, Identifiable {
    case home = 0
    case workouts = 1
    case nutrition = 2
    case progress = 3
    case profile = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .workouts: return "Тренировки"
        case .nutrition: return "Питание"
        case .progress: return "Прогресс"
        case .profile: return "Профиль"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .workouts: return "dumbbell.fill"
        case .nutrition: return "fork.knife"
        case .progress: return "chart.line.uptrend.xyaxis"
        case .profile: return "person.fill"
        }
    }
}

struct LiquidGlassTabBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var activeTabNamespace
    @Binding var selectedTab: AtletTabItem

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AtletTabItem.allCases) { tab in
                let isSelected = (selectedTab == tab)
                Button {
                    guard selectedTab != tab else { return }
                    HapticManager.shared.tabSwitch()
                    withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 18, weight: isSelected ? .bold : .medium))
                            .symbolEffect(.bounce, value: isSelected)
                        Text(tab.title)
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                    .foregroundStyle(isSelected ? Color.atletAccent : Color.atletTextSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 48)
                    .padding(.vertical, 5)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.atletAccent.opacity(0.15))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.atletAccent.opacity(0.28), lineWidth: 0.75)
                                )
                                .matchedGeometryEffect(id: "ActiveTabIndicator", in: activeTabNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .atletLiquidGlass(in: Capsule(), style: .regular, interactive: true)
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }
}
