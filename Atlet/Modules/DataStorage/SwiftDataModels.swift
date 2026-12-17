import Foundation
import SwiftData

enum AtletSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            UserProfile.self,
            ExerciseRecord.self,
            WorkoutProgramRecord.self,
            WorkoutSessionRecord.self,
            ActiveWorkoutDraft.self,
            PersonalRecordEntity.self,
            FoodProductRecord.self,
            NutritionEntryRecord.self,
            WaterIntakeRecord.self,
            RecipeRecord.self,
            SavedMealPlanRecord.self,
            ShoppingListItemRecord.self,
            BodyMeasurementRecord.self,
            UserSettingsRecord.self
        ]
    }
}

enum AtletMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [AtletSchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}

// MARK: - UserProfile

@Model
final class UserProfile {
    var id: UUID = UUID()
    var name: String = "Атлет"
    var age: Int = 25
    var genderRaw: String = GenderOption.notSpecified.rawValue
    var heightCm: Double = 175.0
    var weightKg: Double = 75.0
    var experienceLevelRaw: String = ExperienceLevel.beginner.rawValue
    var fitnessLevelRaw: String = ExperienceLevel.beginner.rawValue
    var trainingDaysPerWeek: Int = 3
    var preferredDaysData: Data = Data()
    var sessionDurationMinutes: Int = 60
    var availableEquipmentData: Data = Data()
    var currentWorkingWeightsData: Data = Data()
    var limitationsData: Data = Data()
    var preferredExerciseIdsData: Data = Data()
    var excludedExerciseIdsData: Data = Data()
    var primaryGoalRaw: String = TrainingGoal.generalFitness.rawValue
    var recoveryLevelRaw: String = RecoveryLevel.normal.rawValue
    var activityLevelRaw: String = ActivityLevel.moderate.rawValue
    var dietaryPreferencesData: Data = Data()
    var allergiesData: Data = Data()
    var mealCountPerDay: Int = 4
    var budgetTierRaw: String = BudgetTier.standard.rawValue
    var hasCompletedOnboarding: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init() {}

    var isMinor: Bool { age < 18 }

    var gender: GenderOption {
        get { GenderOption(rawValue: genderRaw) ?? .notSpecified }
        set { genderRaw = newValue.rawValue }
    }

    var experienceLevel: ExperienceLevel {
        get { ExperienceLevel(rawValue: experienceLevelRaw) ?? .beginner }
        set { experienceLevelRaw = newValue.rawValue }
    }

    var fitnessLevel: ExperienceLevel {
        get { ExperienceLevel(rawValue: fitnessLevelRaw) ?? .beginner }
        set { fitnessLevelRaw = newValue.rawValue }
    }

    var primaryGoal: TrainingGoal {
        get { TrainingGoal(rawValue: primaryGoalRaw) ?? .generalFitness }
        set { primaryGoalRaw = newValue.rawValue }
    }

    var recoveryLevel: RecoveryLevel {
        get { RecoveryLevel(rawValue: recoveryLevelRaw) ?? .normal }
        set { recoveryLevelRaw = newValue.rawValue }
    }

    var activityLevel: ActivityLevel {
        get { ActivityLevel(rawValue: activityLevelRaw) ?? .moderate }
        set { activityLevelRaw = newValue.rawValue }
    }

    var budgetTier: BudgetTier {
        get { BudgetTier(rawValue: budgetTierRaw) ?? .standard }
        set { budgetTierRaw = newValue.rawValue }
    }

    var preferredDays: [DayOfWeek] {
        get { AtletJSONCoding.decode([DayOfWeek].self, from: preferredDaysData, fallback: [.mon, .wed, .fri]) }
        set { preferredDaysData = AtletJSONCoding.encode(newValue) }
    }

    var availableEquipment: [Equipment] {
        get { AtletJSONCoding.decode([Equipment].self, from: availableEquipmentData, fallback: Equipment.allCases) }
        set { availableEquipmentData = AtletJSONCoding.encode(newValue) }
    }

    var currentWorkingWeights: [String: Double] {
        get { AtletJSONCoding.decode([String: Double].self, from: currentWorkingWeightsData, fallback: [:]) }
        set { currentWorkingWeightsData = AtletJSONCoding.encode(newValue) }
    }

    var limitations: [InjuryLimitation] {
        get { AtletJSONCoding.decode([InjuryLimitation].self, from: limitationsData, fallback: []) }
        set { limitationsData = AtletJSONCoding.encode(newValue) }
    }

    var preferredExerciseIds: [String] {
        get { AtletJSONCoding.decode([String].self, from: preferredExerciseIdsData, fallback: []) }
        set { preferredExerciseIdsData = AtletJSONCoding.encode(newValue) }
    }

    var excludedExerciseIds: [String] {
        get { AtletJSONCoding.decode([String].self, from: excludedExerciseIdsData, fallback: []) }
        set { excludedExerciseIdsData = AtletJSONCoding.encode(newValue) }
    }

    var dietaryPreferences: [DietaryPreference] {
        get { AtletJSONCoding.decode([DietaryPreference].self, from: dietaryPreferencesData, fallback: [.balanced]) }
        set { dietaryPreferencesData = AtletJSONCoding.encode(newValue) }
    }

    var allergies: [Allergen] {
        get { AtletJSONCoding.decode([Allergen].self, from: allergiesData, fallback: []) }
        set { allergiesData = AtletJSONCoding.encode(newValue) }
    }
}

// MARK: - ExerciseRecord

@Model
final class ExerciseRecord {
    var id: UUID = UUID()
    var key: String = ""
    var name: String = ""
    var primaryMuscleRaw: String = MuscleGroup.chest.rawValue
    var secondaryMusclesData: Data = Data()
    var equipmentRaw: String = Equipment.barbell.rawValue
    var movementPatternRaw: String = MovementPattern.horizontalPush.rawValue
    var difficultyRaw: String = ExperienceLevel.beginner.rawValue
    var isCompound: Bool = true
    var minWeightIncrementKg: Double = 2.5
    var jointStressData: Data = Data()
    var techniqueStepsData: Data = Data()
    var commonMistakesData: Data = Data()
    var safetyNotes: String = ""
    var alternativeIdsData: Data = Data()
    var isCustom: Bool = false
    var isFavorite: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init() {}

    var primaryMuscle: MuscleGroup {
        get { MuscleGroup(rawValue: primaryMuscleRaw) ?? .chest }
        set { primaryMuscleRaw = newValue.rawValue }
    }

    var secondaryMuscles: [MuscleGroup] {
        get { AtletJSONCoding.decode([MuscleGroup].self, from: secondaryMusclesData, fallback: []) }
        set { secondaryMusclesData = AtletJSONCoding.encode(newValue) }
    }

    var equipment: Equipment {
        get { Equipment(rawValue: equipmentRaw) ?? .barbell }
        set { equipmentRaw = newValue.rawValue }
    }

    var movementPattern: MovementPattern {
        get { MovementPattern(rawValue: movementPatternRaw) ?? .horizontalPush }
        set { movementPatternRaw = newValue.rawValue }
    }

    var difficulty: ExperienceLevel {
        get { ExperienceLevel(rawValue: difficultyRaw) ?? .beginner }
        set { difficultyRaw = newValue.rawValue }
    }

    var jointStressTags: [InjuryLimitation] {
        get { AtletJSONCoding.decode([InjuryLimitation].self, from: jointStressData, fallback: []) }
        set { jointStressData = AtletJSONCoding.encode(newValue) }
    }

    var techniqueSteps: [String] {
        get { AtletJSONCoding.decode([String].self, from: techniqueStepsData, fallback: []) }
        set { techniqueStepsData = AtletJSONCoding.encode(newValue) }
    }

    var commonMistakes: [String] {
        get { AtletJSONCoding.decode([String].self, from: commonMistakesData, fallback: []) }
        set { commonMistakesData = AtletJSONCoding.encode(newValue) }
    }

    var alternativeIds: [String] {
        get { AtletJSONCoding.decode([String].self, from: alternativeIdsData, fallback: []) }
        set { alternativeIdsData = AtletJSONCoding.encode(newValue) }
    }
}

// MARK: - WorkoutProgramRecord

@Model
final class WorkoutProgramRecord {
    var id: UUID = UUID()
    var key: String = ""
    var name: String = ""
    var programDescription: String = ""
    var rationale: String = ""
    var difficultyRaw: String = ExperienceLevel.beginner.rawValue
    var goalRaw: String = TrainingGoal.generalFitness.rawValue
    var splitTypeRaw: String = SplitType.fullBody.rawValue
    var periodizationTypeRaw: String = PeriodizationType.linear.rawValue
    var durationWeeks: Int = 8
    var daysPerWeek: Int = 3
    var requiredEquipmentData: Data = Data()
    var progressionPrinciple: String = ""
    var adultOnly: Bool = false
    var sourceTypeRaw: String = ProgramSourceType.builtIn.rawValue
    var isActive: Bool = false
    var currentCycleWeek: Int = 1
    var cycleStartDate: Date = Date()
    var daysData: Data = Data()
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init() {}

    var difficulty: ExperienceLevel {
        get { ExperienceLevel(rawValue: difficultyRaw) ?? .beginner }
        set { difficultyRaw = newValue.rawValue }
    }

    var goal: TrainingGoal {
        get { TrainingGoal(rawValue: goalRaw) ?? .generalFitness }
        set { goalRaw = newValue.rawValue }
    }

    var splitType: SplitType {
        get { SplitType(rawValue: splitTypeRaw) ?? .fullBody }
        set { splitTypeRaw = newValue.rawValue }
    }

    var periodizationType: PeriodizationType {
        get { PeriodizationType(rawValue: periodizationTypeRaw) ?? .linear }
        set { periodizationTypeRaw = newValue.rawValue }
    }

    var sourceType: ProgramSourceType {
        get { ProgramSourceType(rawValue: sourceTypeRaw) ?? .builtIn }
        set { sourceTypeRaw = newValue.rawValue }
    }

    var requiredEquipment: [Equipment] {
        get { AtletJSONCoding.decode([Equipment].self, from: requiredEquipmentData, fallback: []) }
        set { requiredEquipmentData = AtletJSONCoding.encode(newValue) }
    }

    var days: [PlannedWorkoutDay] {
        get { AtletJSONCoding.decode([PlannedWorkoutDay].self, from: daysData, fallback: []) }
        set { daysData = AtletJSONCoding.encode(newValue) }
    }
}

// MARK: - WorkoutSessionRecord (Immutable history snapshot)

@Model
final class WorkoutSessionRecord {
    var id: UUID = UUID()
    var programId: UUID?
    var programNameSnapshot: String = ""
    var dayName: String = ""
    var startedAt: Date = Date()
    var finishedAt: Date = Date()
    var durationSeconds: Int = 0
    var totalVolumeKg: Double = 0
    var subjectiveDifficultyRPE: Double = 7.5
    var notes: String = ""
    var exercisesData: Data = Data()
    var personalRecordsCount: Int = 0
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init() {}

    var exercises: [PerformedExercise] {
        get { AtletJSONCoding.decode([PerformedExercise].self, from: exercisesData, fallback: []) }
        set { exercisesData = AtletJSONCoding.encode(newValue) }
    }
}

// MARK: - ActiveWorkoutDraft (Instant crash-safe recovery)

@Model
final class ActiveWorkoutDraft {
    var id: UUID = UUID()
    var programId: UUID?
    var programName: String = ""
    var dayName: String = ""
    var startedAt: Date = Date()
    var pausedAt: Date?
    var accumulatedPausedSeconds: Int = 0
    var currentExerciseIndex: Int = 0
    var exercisesData: Data = Data()
    var notes: String = ""
    var isPaused: Bool = false
    var updatedAt: Date = Date()

    init() {}

    var exercises: [PerformedExercise] {
        get { AtletJSONCoding.decode([PerformedExercise].self, from: exercisesData, fallback: []) }
        set { exercisesData = AtletJSONCoding.encode(newValue) }
    }
}

// MARK: - PersonalRecordEntity

@Model
final class PersonalRecordEntity {
    var id: UUID = UUID()
    var exerciseKey: String = ""
    var exerciseName: String = ""
    var recordTypeRaw: String = PersonalRecordType.maxWeight.rawValue
    var value: Double = 0
    var weightKg: Double = 0
    var reps: Int = 0
    var achievedAt: Date = Date()
    var sessionId: UUID?
    var createdAt: Date = Date()

    init() {}

    var recordType: PersonalRecordType {
        get { PersonalRecordType(rawValue: recordTypeRaw) ?? .maxWeight }
        set { recordTypeRaw = newValue.rawValue }
    }
}

// MARK: - FoodProductRecord

@Model
final class FoodProductRecord {
    var id: UUID = UUID()
    var key: String = ""
    var name: String = ""
    var brand: String = ""
    var barcode: String?
    var category: String = "Прочее"
    var kcalPer100g: Double = 0
    var proteinPer100g: Double = 0
    var fatPer100g: Double = 0
    var carbsPer100g: Double = 0
    var fiberPer100g: Double = 0
    var defaultServingGrams: Double = 100
    var defaultServingName: String = "100 г"
    var allergensData: Data = Data()
    var isVegetarian: Bool = true
    var isVegan: Bool = false
    var isBudgetFriendly: Bool = true
    var isCustom: Bool = false
    var isFavorite: Bool = false
    var sourceRaw: String = "local"
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init() {}

    var allergens: [Allergen] {
        get { AtletJSONCoding.decode([Allergen].self, from: allergensData, fallback: []) }
        set { allergensData = AtletJSONCoding.encode(newValue) }
    }
}

// MARK: - NutritionEntryRecord

@Model
final class NutritionEntryRecord {
    var id: UUID = UUID()
    var dateDayKey: String = ""
    var loggedAt: Date = Date()
    var mealSlotRaw: String = MealSlot.breakfast.rawValue
    var itemName: String = ""
    var foodKey: String?
    var recipeKey: String?
    var grams: Double = 100
    var servings: Double = 1
    var kcal: Double = 0
    var protein: Double = 0
    var fat: Double = 0
    var carbs: Double = 0
    var fiber: Double = 0
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init() {}

    var mealSlot: MealSlot {
        get { MealSlot(rawValue: mealSlotRaw) ?? .breakfast }
        set { mealSlotRaw = newValue.rawValue }
    }
}

// MARK: - WaterIntakeRecord

@Model
final class WaterIntakeRecord {
    var id: UUID = UUID()
    var dateDayKey: String = ""
    var milliliters: Int = 0
    var updatedAt: Date = Date()

    init() {}
}

// MARK: - RecipeRecord

@Model
final class RecipeRecord {
    var id: UUID = UUID()
    var key: String = ""
    var name: String = ""
    var categoriesData: Data = Data()
    var servings: Int = 1
    var prepTimeMinutes: Int = 15
    var budgetTierRaw: String = BudgetTier.standard.rawValue
    var ingredientsData: Data = Data()
    var stepsData: Data = Data()
    var substitutionsData: Data = Data()
    var allergensData: Data = Data()
    var dietaryTagsData: Data = Data()
    var kcalPerServing: Double = 0
    var proteinPerServing: Double = 0
    var fatPerServing: Double = 0
    var carbsPerServing: Double = 0
    var fiberPerServing: Double = 0
    var isMealPrepFriendly: Bool = false
    var isFavorite: Bool = false
    var isCustom: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init() {}

    var categories: [RecipeCategory] {
        get { AtletJSONCoding.decode([RecipeCategory].self, from: categoriesData, fallback: []) }
        set { categoriesData = AtletJSONCoding.encode(newValue) }
    }

    var budgetTier: BudgetTier {
        get { BudgetTier(rawValue: budgetTierRaw) ?? .standard }
        set { budgetTierRaw = newValue.rawValue }
    }

    var ingredients: [RecipeIngredientItem] {
        get { AtletJSONCoding.decode([RecipeIngredientItem].self, from: ingredientsData, fallback: []) }
        set { ingredientsData = AtletJSONCoding.encode(newValue) }
    }

    var steps: [String] {
        get { AtletJSONCoding.decode([String].self, from: stepsData, fallback: []) }
        set { stepsData = AtletJSONCoding.encode(newValue) }
    }

    var substitutions: [String] {
        get { AtletJSONCoding.decode([String].self, from: substitutionsData, fallback: []) }
        set { substitutionsData = AtletJSONCoding.encode(newValue) }
    }

    var allergens: [Allergen] {
        get { AtletJSONCoding.decode([Allergen].self, from: allergensData, fallback: []) }
        set { allergensData = AtletJSONCoding.encode(newValue) }
    }

    var dietaryTags: [DietaryPreference] {
        get { AtletJSONCoding.decode([DietaryPreference].self, from: dietaryTagsData, fallback: []) }
        set { dietaryTagsData = AtletJSONCoding.encode(newValue) }
    }
}

// MARK: - SavedMealPlanRecord

@Model
final class SavedMealPlanRecord {
    var id: UUID = UUID()
    var name: String = ""
    var isWeekly: Bool = false
    var isFavorite: Bool = false
    var daysData: Data = Data()
    var createdAt: Date = Date()

    init() {}

    var days: [MealPlanDay] {
        get { AtletJSONCoding.decode([MealPlanDay].self, from: daysData, fallback: []) }
        set { daysData = AtletJSONCoding.encode(newValue) }
    }
}

// MARK: - ShoppingListItemRecord

@Model
final class ShoppingListItemRecord {
    var id: UUID = UUID()
    var name: String = ""
    var category: String = "Продукты"
    var grams: Double = 0
    var unit: String = "г"
    var isChecked: Bool = false
    var createdAt: Date = Date()

    init() {}
}

// MARK: - BodyMeasurementRecord

@Model
final class BodyMeasurementRecord {
    var id: UUID = UUID()
    var date: Date = Date()
    var weightKg: Double = 70
    var waistCm: Double?
    var chestCm: Double?
    var armCm: Double?
    var thighCm: Double?
    var notes: String = ""
    var createdAt: Date = Date()

    init() {}
}

// MARK: - UserSettingsRecord

@Model
final class UserSettingsRecord {
    var id: UUID = UUID()
    var themeModeRaw: String = AppThemeMode.system.rawValue
    var progressionModeRaw: String = ProgressionMode.doubleProgression.rawValue
    var customWeightStepKg: Double = 2.5
    var showCaloriesForAdult: Bool = true
    var shareTrainingDataWithAI: Bool = false
    var aiBackendURL: String = ""
    var enableWorkoutReminders: Bool = true
    var workoutReminderHour: Int = 18
    var workoutReminderMinute: Int = 0
    var enableRestTimerNotifications: Bool = true
    var enableCycleNotifications: Bool = true
    var enableDeloadNotifications: Bool = true
    var enableMealReminders: Bool = false
    var enableRecoveryReminders: Bool = true
    var healthKitEnabled: Bool = false
    var updatedAt: Date = Date()

    init() {}

    var themeMode: AppThemeMode {
        get { AppThemeMode(rawValue: themeModeRaw) ?? .system }
        set { themeModeRaw = newValue.rawValue }
    }

    var progressionMode: ProgressionMode {
        get { ProgressionMode(rawValue: progressionModeRaw) ?? .doubleProgression }
        set { progressionModeRaw = newValue.rawValue }
    }
}
