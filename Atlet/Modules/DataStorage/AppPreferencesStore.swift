import Foundation
import Observation

enum FoodVisionMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case offline
    case hybrid
    case maxAccuracy

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .offline: return "На iPhone"
        case .hybrid: return "Если есть сомнения"
        case .maxAccuracy: return "Подробный анализ"
        }
    }

    var shortDescription: String {
        switch self {
        case .offline:
            return "Модель встроена в приложение. Фото остаётся на вашем устройстве."
        case .hybrid:
            return "iPhone проверяет снимок первым. С вашего разрешения неоднозначные снимки отправляются на указанный ниже сервер."
        case .maxAccuracy:
            return "Дополнительный анализ центра снимка. Если разрешено, сервер также проверяет новые блюда."
        }
    }
}

private struct PersistedAppPreferences: Codable {
    var enableHaptics: Bool = true
    var foodVisionModeRaw: String = FoodVisionMode.offline.rawValue
    var foodVisionCloudConsent: Bool = false
    var fridgeItems: [FridgeIngredientItem] = []
    var personalFoodMemory: [PersonalFoodMemoryItem] = []
    var recentlyCookedRecipeKeys: [String] = []
    var savedProfileBackups: [SavedProfileSlot] = []
}

@MainActor
@Observable
final class AppPreferencesStore {
    static let shared = AppPreferencesStore()

    var enableHaptics: Bool = true {
        didSet {
            HapticManager.shared.isEnabled = enableHaptics
            save()
        }
    }
    var foodVisionMode: FoodVisionMode = .offline {
        didSet { save() }
    }
    var foodVisionCloudConsent: Bool = false {
        didSet { save() }
    }
    var fridgeItems: [FridgeIngredientItem] = [] {
        didSet { save() }
    }
    var personalFoodMemory: [PersonalFoodMemoryItem] = [] {
        didSet { save() }
    }
    var recentlyCookedRecipeKeys: [String] = [] {
        didSet { save() }
    }
    var savedProfileBackups: [SavedProfileSlot] = [] {
        didSet { save() }
    }

    private var isBootstrapping = true

    private var fileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent("Atlet", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("preferences_v2.json")
    }

    private init() {
        load()
        isBootstrapping = false
        HapticManager.shared.isEnabled = enableHaptics
    }

    func recordCookedRecipe(_ key: String) {
        var next = recentlyCookedRecipeKeys.filter { $0 != key }
        next.insert(key, at: 0)
        if next.count > 25 {
            next = Array(next.prefix(25))
        }
        recentlyCookedRecipeKeys = next
    }

    func addFridgeItem(name: String, grams: Double = 200, category: String = "Прочее") {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let idx = fridgeItems.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }) {
            fridgeItems[idx].grams += max(10, grams)
        } else {
            fridgeItems.insert(FridgeIngredientItem(name: trimmed, grams: max(10, grams), category: category), at: 0)
        }
    }

    func rememberConfirmedDish(
        dishName: String,
        featurePrintData: Data?,
        colorSignature: [Float],
        components: [PersonalFoodMemoryComponent]
    ) {
        let trimmed = dishName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !components.isEmpty else { return }
        if let idx = personalFoodMemory.firstIndex(where: { $0.dishName.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }) {
            personalFoodMemory[idx].featurePrintData = featurePrintData ?? personalFoodMemory[idx].featurePrintData
            if !colorSignature.isEmpty { personalFoodMemory[idx].colorSignature = colorSignature }
            personalFoodMemory[idx].components = components
            personalFoodMemory[idx].confirmedCount += 1
            personalFoodMemory[idx].updatedAt = Date()
        } else {
            let item = PersonalFoodMemoryItem(
                dishName: trimmed,
                featurePrintData: featurePrintData,
                colorSignature: colorSignature,
                components: components,
                confirmedCount: 1,
                updatedAt: Date()
            )
            personalFoodMemory.insert(item, at: 0)
            if personalFoodMemory.count > 80 {
                personalFoodMemory = Array(personalFoodMemory.prefix(80))
            }
        }
    }

    func makeBackupSnapshot() -> BackupAppPreferences {
        BackupAppPreferences(
            enableHaptics: enableHaptics,
            foodVisionModeRaw: foodVisionMode.rawValue,
            foodVisionCloudConsent: false,
            fridgeItems: fridgeItems,
            personalFoodMemory: personalFoodMemory,
            recentlyCookedRecipeKeys: recentlyCookedRecipeKeys
        )
    }

    func restore(from backup: BackupAppPreferences) {
        isBootstrapping = true
        enableHaptics = backup.enableHaptics
        foodVisionMode = FoodVisionMode(rawValue: backup.foodVisionModeRaw) ?? .offline
        // A transferred profile must not authorize a new device or a different endpoint.
        foodVisionCloudConsent = false
        fridgeItems = backup.fridgeItems
        personalFoodMemory = backup.personalFoodMemory
        recentlyCookedRecipeKeys = backup.recentlyCookedRecipeKeys
        HapticManager.shared.isEnabled = enableHaptics
        isBootstrapping = false
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(PersistedAppPreferences.self, from: data) else {
            return
        }
        enableHaptics = decoded.enableHaptics
        foodVisionMode = FoodVisionMode(rawValue: decoded.foodVisionModeRaw) ?? .hybrid
        foodVisionCloudConsent = decoded.foodVisionCloudConsent
        fridgeItems = decoded.fridgeItems
        personalFoodMemory = decoded.personalFoodMemory
        recentlyCookedRecipeKeys = decoded.recentlyCookedRecipeKeys
        savedProfileBackups = decoded.savedProfileBackups
    }

    private func save() {
        guard !isBootstrapping else { return }
        let payload = PersistedAppPreferences(
            enableHaptics: enableHaptics,
            foodVisionModeRaw: foodVisionMode.rawValue,
            foodVisionCloudConsent: foodVisionCloudConsent,
            fridgeItems: fridgeItems,
            personalFoodMemory: personalFoodMemory,
            recentlyCookedRecipeKeys: recentlyCookedRecipeKeys,
            savedProfileBackups: savedProfileBackups
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
