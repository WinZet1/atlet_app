import Foundation

struct WidgetSnapshot: Codable {
    var updatedAt: Date = Date()
    var activeProgramName: String = "Нет активной программы"
    var nextWorkoutTitle: String = "Запланируйте тренировку"
    var currentCycleWeek: Int = 1
    var totalCycleWeeks: Int = 8
    var cyclePhaseName: String = "Базовый этап"
    var workoutsThisWeek: Int = 0
    var plannedWorkoutsPerWeek: Int = 3
    var weeklyDaysCompleted: [String] = []
    var latestPRTitle: String = "Пока нет рекордов"
    var latestPRValue: String = "—"
    var plannedMealsSummary: [String] = ["Завтрак", "Обед", "Ужин"]
}

enum WidgetSnapshotStore {
    static let appGroupIdentifier = "group.com.atlet.fitness"
    private static let storageKey = "atlet.widget.snapshot.v1"

    static func save(_ snapshot: WidgetSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }

        #if FULL_CAPABILITIES
        if let sharedDefaults = UserDefaults(suiteName: appGroupIdentifier) {
            sharedDefaults.set(data, forKey: storageKey)
        }
        #endif
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    static func load() -> WidgetSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        #if FULL_CAPABILITIES
        if let sharedDefaults = UserDefaults(suiteName: appGroupIdentifier),
           let data = sharedDefaults.data(forKey: storageKey),
           let decoded = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return decoded
        }
        #endif

        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return decoded
        }
        return WidgetSnapshot()
    }
}
