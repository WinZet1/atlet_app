import SwiftUI

struct MainTabView: View {
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTab: AtletTabItem = .home

    var body: some View {
        ZStack {
            tabLayer(.home) {
                HomeDashboardView()
            }
            tabLayer(.workouts) {
                WorkoutsHubView()
            }
            tabLayer(.nutrition) {
                NutritionHubView()
            }
            tabLayer(.progress) {
                AnalyticsHubView()
            }
            tabLayer(.profile) {
                ProfileHubView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                if workoutManager.hasActiveSession && !workoutManager.isPresentingWorkoutScreen {
                    activeWorkoutMiniBar
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }

                LiquidGlassTabBar(selectedTab: $selectedTab)
            }
            .animation(AtletAnimation.spring(reduceMotion: reduceMotion), value: workoutManager.hasActiveSession)
            .animation(AtletAnimation.spring(reduceMotion: reduceMotion), value: workoutManager.isPresentingWorkoutScreen)
        }
        .fullScreenCover(isPresented: Bindable(workoutManager).isPresentingWorkoutScreen) {
            ActiveWorkoutView()
        }
    }

    @ViewBuilder
    private func tabLayer<Content: View>(_ tab: AtletTabItem, @ViewBuilder content: () -> Content) -> some View {
        let isActive = (selectedTab == tab)
        content()
            .opacity(isActive ? 1 : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
            .zIndex(isActive ? 1 : 0)
    }

    private var activeWorkoutMiniBar: some View {
        Button {
            HapticManager.shared.primaryButton()
            workoutManager.isPresentingWorkoutScreen = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.atletAccentGradient)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(workoutManager.dayName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.atletTextPrimary)
                        .lineLimit(1)
                    Text(workoutManager.restTimer.isRunning
                         ? "Отдых: \(workoutManager.restTimer.formattedRemaining)"
                         : "Тренировка • \(workoutManager.formattedElapsed)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(workoutManager.restTimer.isRunning ? Color.atletAccent : Color.atletTextSecondary)
                }

                Spacer()

                Text("Открыть")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.atletAccent)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .atletLiquidGlass(in: Capsule(), style: .prominent, interactive: true)
            .padding(.horizontal, 16)
        }
        .buttonStyle(LiquidGlassButtonStyle())
    }
}
