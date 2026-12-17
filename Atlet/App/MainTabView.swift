import SwiftUI

struct MainTabView: View {
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @State private var selectedTab: Int = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                HomeDashboardView()
                    .tabItem {
                        Label("Главная", systemImage: "house.fill")
                    }
                    .tag(0)

                WorkoutsHubView()
                    .tabItem {
                        Label("Тренировки", systemImage: "dumbbell.fill")
                    }
                    .tag(1)

                NutritionHubView()
                    .tabItem {
                        Label("Питание", systemImage: "fork.knife")
                    }
                    .tag(2)

                AnalyticsHubView()
                    .tabItem {
                        Label("Прогресс", systemImage: "chart.line.uptrend.xyaxis")
                    }
                    .tag(3)

                ProfileHubView()
                    .tabItem {
                        Label("Профиль", systemImage: "person.fill")
                    }
                    .tag(4)
            }
            .tint(Color.atletAccent)

            if workoutManager.hasActiveSession && !workoutManager.isPresentingWorkoutScreen {
                Button {
                    workoutManager.isPresentingWorkoutScreen = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "figure.strengthtraining.traditional")
                            .foregroundStyle(.white)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(workoutManager.dayName)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                            Text(workoutManager.restTimer.isRunning
                                 ? "Отдых: \(workoutManager.restTimer.formattedRemaining)"
                                 : "Идёт тренировка • \(workoutManager.formattedElapsed)")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        Spacer()
                        Text("Открыть")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.white)
                            .foregroundStyle(Color.atletAccent)
                            .clipShape(Capsule())
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.atletAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.bottom, 56)
            }
        }
        .fullScreenCover(isPresented: Bindable(workoutManager).isPresentingWorkoutScreen) {
            ActiveWorkoutView()
        }
    }
}
