import Foundation

// MARK: - Seed JSON DTOs

struct SeedExerciseDTO: Codable, Identifiable {
    let id: String
    let name: String
    let primaryMuscle: MuscleGroup
    let secondaryMuscles: [MuscleGroup]
    let equipment: Equipment
    let movementPattern: MovementPattern
    let difficulty: ExperienceLevel
    let isCompound: Bool
    let minWeightIncrementKg: Double
    let jointStressTags: [InjuryLimitation]
    let techniqueSteps: [String]
    let commonMistakes: [String]
    let safetyNotes: String
    let alternativeIds: [String]
    var startImage: String? = nil
    var endImage: String? = nil
}

struct SeedProgramDTO: Codable, Identifiable {
    let id: String
    let name: String
    let description: String
    let rationale: String
    let difficulty: ExperienceLevel
    let goal: TrainingGoal
    let splitType: SplitType
    let periodizationType: PeriodizationType
    let durationWeeks: Int
    let daysPerWeek: Int
    let requiredEquipment: [Equipment]
    let progressionPrinciple: String
    let adultOnly: Bool
    let days: [SeedProgramDayDTO]
    var coverImage: String? = nil
}

struct SeedProgramDayDTO: Codable {
    let name: String
    let exercises: [SeedProgramExerciseDTO]
}

struct SeedProgramExerciseDTO: Codable {
    let exerciseId: String
    let warmupSets: Int
    let workingSets: Int
    let repMin: Int
    let repMax: Int
    let restSeconds: Int
    let targetRIR: Int
    let supersetGroup: String?
}

struct SeedFoodDTO: Codable, Identifiable {
    let id: String
    let name: String
    let category: String
    let kcalPer100g: Double
    let proteinPer100g: Double
    let fatPer100g: Double
    let carbsPer100g: Double
    let fiberPer100g: Double
    let defaultServingGrams: Double
    let defaultServingName: String
    let allergens: [Allergen]
    let isVegetarian: Bool
    let isVegan: Bool
    let isBudgetFriendly: Bool
    var state: String? = nil
    var yieldFactor: Double? = nil
    var nutritionSource: String? = nil
}

struct RecipeIngredientItem: Codable, Hashable, Identifiable {
    var id: String { foodId }
    var foodId: String
    var foodName: String
    var grams: Double
}

struct SeedRecipeDTO: Codable, Identifiable {
    let id: String
    let name: String
    let description: String?
    let categories: [RecipeCategory]
    let servings: Int
    let prepTimeMinutes: Int
    let prepMinutes: Int?
    let cookMinutes: Int?
    let difficulty: String?
    let equipment: [String]?
    let storageAdvice: String?
    let budgetTier: BudgetTier
    let ingredients: [RecipeIngredientItem]
    let steps: [String]
    let substitutions: [String]
    let allergens: [Allergen]
    let dietaryTags: [DietaryPreference]
    let kcalPerServing: Double
    let proteinPerServing: Double
    let fatPerServing: Double
    let carbsPerServing: Double
    let fiberPerServing: Double
    let isMealPrepFriendly: Bool
    let totalWeightGrams: Double?
    let kcalPer100g: Double?
    let proteinPer100g: Double?
    let fatPer100g: Double?
    let carbsPer100g: Double?
    let fiberPer100g: Double?
    let nutritionSource: String?
    let dishImage: String?
}

struct ArticleSectionDTO: Codable, Hashable, Identifiable {
    var id: String { heading }
    let heading: String
    let body: String
}

struct KnowledgeArticleDTO: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let topic: String
    let readTimeMinutes: Int
    let summary: String
    let sections: [ArticleSectionDTO]
    let takeaways: [String]
    let sources: [String]
}

// MARK: - Domain Value Types stored inside SwiftData JSON blobs

struct PlannedExercise: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var exerciseKey: String
    var exerciseName: String
    var primaryMuscle: MuscleGroup
    var equipment: Equipment
    var warmupSets: Int = 1
    var workingSets: Int = 3
    var repMin: Int = 8
    var repMax: Int = 12
    var recommendedWeightKg: Double?
    var restSeconds: Int = 90
    var targetRIR: Int = 2
    var supersetGroup: String?
    var hasDropSet: Bool = false
    var notes: String = ""
}

struct PlannedWorkoutDay: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var exercises: [PlannedExercise]
}

struct PerformedSet: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var setNumber: Int
    var setType: SetType = .working
    var weightKg: Double
    var reps: Int
    var rir: Int?
    var rpe: Double?
    var previousSummary: String?
    var isCompleted: Bool = false
    var isPersonalRecord: Bool = false
}

struct PerformedExercise: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var exerciseKey: String
    var exerciseName: String
    var primaryMuscle: MuscleGroup
    var secondaryMuscles: [MuscleGroup] = []
    var equipment: Equipment
    var targetRepMin: Int = 8
    var targetRepMax: Int = 12
    var restSeconds: Int = 90
    var targetRIR: Int = 2
    var supersetGroup: String?
    var notes: String = ""
    var isSkipped: Bool = false
    var sets: [PerformedSet]
}

struct MealPlanEntryItem: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var slot: MealSlot
    var recipeKey: String
    var title: String
    var servings: Double = 1.0
    var kcal: Double
    var protein: Double
    var fat: Double
    var carbs: Double
    var fiber: Double
    var prepTimeMinutes: Int
    var ingredients: [RecipeIngredientItem]
}

struct MealPlanDay: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var dayTitle: String
    var entries: [MealPlanEntryItem]
}

// MARK: - Export / Backup DTOs

struct ExportableProgram: Codable {
    var version: Int = 1
    var name: String
    var description: String
    var rationale: String
    var difficulty: ExperienceLevel
    var goal: TrainingGoal
    var splitType: SplitType
    var periodizationType: PeriodizationType
    var durationWeeks: Int
    var daysPerWeek: Int
    var requiredEquipment: [Equipment]
    var progressionPrinciple: String
    var days: [PlannedWorkoutDay]
}

struct AtletBackupBundle: Codable {
    var schemaVersion: Int = 1
    var exportedAt: Date = Date()
    var profile: BackupUserProfile?
    var customExercises: [SeedExerciseDTO]
    var programs: [ExportableProgram]
    var sessions: [BackupWorkoutSession]
    var personalRecords: [BackupPersonalRecord]
    var customFoods: [SeedFoodDTO]
    var nutritionEntries: [BackupNutritionEntry]
    var bodyMeasurements: [BackupBodyMeasurement]
    var preferences: BackupAppPreferences? = nil
}

struct BackupAppPreferences: Codable {
    var enableHaptics: Bool = true
    var foodVisionModeRaw: String = "hybrid"
    var foodVisionCloudConsent: Bool = false
    var fridgeItems: [FridgeIngredientItem] = []
    var personalFoodMemory: [PersonalFoodMemoryItem] = []
    var recentlyCookedRecipeKeys: [String] = []
}

struct FridgeIngredientItem: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var grams: Double = 200
    var category: String = "Прочее"
    var addedAt: Date = Date()
}

struct PersonalFoodMemoryComponent: Codable, Identifiable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var foodKey: String?
    var proportion: Double
    var cookingMethod: String = "cooked"
    var taxonomyId: String? = nil
}

struct PersonalFoodMemoryItem: Codable, Identifiable, Hashable, Sendable {
    var id: UUID = UUID()
    var dishName: String
    var featurePrintData: Data?
    var colorSignature: [Float] = []
    var components: [PersonalFoodMemoryComponent]
    var confirmedCount: Int = 1
    var updatedAt: Date = Date()
}

struct SavedProfileSlot: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var label: String
    var goalSummary: String
    var updatedAt: Date = Date()
    var backupPayloadData: Data
}

struct BackupUserProfile: Codable {
    var name: String
    var age: Int
    var gender: GenderOption
    var heightCm: Double
    var weightKg: Double
    var experienceLevel: ExperienceLevel
    var fitnessLevel: ExperienceLevel
    var trainingDaysPerWeek: Int
    var preferredDays: [DayOfWeek]
    var sessionDurationMinutes: Int
    var availableEquipment: [Equipment]
    var currentWorkingWeights: [String: Double]
    var limitations: [InjuryLimitation]
    var primaryGoal: TrainingGoal
    var activityLevel: ActivityLevel
    var dietaryPreferences: [DietaryPreference]
    var allergies: [Allergen]
    var mealCountPerDay: Int
    var budgetTier: BudgetTier
}

struct BackupWorkoutSession: Codable {
    var id: UUID
    var programNameSnapshot: String
    var dayName: String
    var startedAt: Date
    var finishedAt: Date
    var durationSeconds: Int
    var totalVolumeKg: Double
    var subjectiveDifficultyRPE: Double
    var notes: String
    var exercises: [PerformedExercise]
}

struct BackupPersonalRecord: Codable {
    var exerciseKey: String
    var exerciseName: String
    var recordType: PersonalRecordType
    var value: Double
    var weightKg: Double
    var reps: Int
    var achievedAt: Date
}

struct BackupNutritionEntry: Codable {
    var dateDayKey: String
    var loggedAt: Date
    var mealSlot: MealSlot
    var itemName: String
    var foodKey: String?
    var recipeKey: String?
    var grams: Double
    var servings: Double
    var kcal: Double
    var protein: Double
    var fat: Double
    var carbs: Double
    var fiber: Double
}

struct BackupBodyMeasurement: Codable {
    var date: Date
    var weightKg: Double
    var waistCm: Double?
    var chestCm: Double?
    var armCm: Double?
    var thighCm: Double?
    var notes: String
}

// MARK: - JSON Coding Helpers

enum AtletJSONCoding {
    static func encode<T: Encodable>(_ value: T) -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(value)) ?? Data()
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data, fallback: T) -> T {
        guard !data.isEmpty else { return fallback }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(type, from: data)) ?? fallback
    }
}
