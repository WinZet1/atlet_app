import SwiftData
import SwiftUI

@main
struct AtletApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let container: ModelContainer
    @State private var workoutManager = ActiveWorkoutManager()

    init() {
        do {
            container = try DataContainerFactory.makeContainer(inMemory: false, enableCloudKit: false)
        } catch {
            // Fallback in-memory container avoids launch crashes on corrupted local store
            container = try! DataContainerFactory.makeContainer(inMemory: true, enableCloudKit: false)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootAppView()
                .environment(workoutManager)
                .modelContainer(container)
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .background, .inactive:
                        workoutManager.persistDraftImmediately()
                    case .active:
                        workoutManager.handleAppBecameActive()
                    @unknown default:
                        break
                    }
                }
        }
    }
}

private struct RootAppView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var isSeeded = false

    private var themePreference: ColorScheme? {
        settingsList.first?.themeMode.preferredColorScheme
    }

    private var needsOnboarding: Bool {
        guard let profile = profiles.first else { return true }
        return !profile.hasCompletedOnboarding
    }

    var body: some View {
        Group {
            if !isSeeded {
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(Color.atletAccent.opacity(0.14))
                            .frame(width: 84, height: 84)
                        Image(systemName: "dumbbell.fill")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Color.atletAccent)
                    }
                    Text("Атлет")
                        .font(.largeTitle.weight(.heavy))
                        .foregroundStyle(Color.atletTextPrimary)
                    ProgressView("Подготовка базы упражнений и рецептов...")
                        .font(.subheadline)
                        .foregroundStyle(Color.atletTextSecondary)
                }
                .padding(32)
                .atletLiquidGlass(in: RoundedRectangle(cornerRadius: 28, style: .continuous), style: .regular)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.atletBackground)
            } else if needsOnboarding {
                OnboardingFlowView {
                    // SwiftData @Query automatically transitions to MainTabView
                }
            } else {
                MainTabView()
            }
        }
        .preferredColorScheme(themePreference)
        .task {
            if !isSeeded {
                let _ = AppPreferencesStore.shared
                try? SeedDataLoader.shared.seedIfNeeded(context: modelContext)
                SeedMediaCatalog.shared.preloadIfNeeded()
                workoutManager.attachContext(modelContext)
                isSeeded = true
            }
        }
    }
}
