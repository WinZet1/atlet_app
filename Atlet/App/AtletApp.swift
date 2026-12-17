import SwiftData
import SwiftUI

@main
struct AtletApp: App {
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
                ProgressView("Подготовка базы упражнений и рецептов...")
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
                try? SeedDataLoader.shared.seedIfNeeded(context: modelContext)
                workoutManager.attachContext(modelContext)
                isSeeded = true
            }
        }
    }
}
