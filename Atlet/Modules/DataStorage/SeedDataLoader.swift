import Foundation
import SwiftData

final class SeedDataLoader {
    static let shared = SeedDataLoader()

    private var cachedArticles: [KnowledgeArticleDTO]?

    private init() {}

    func loadArticles(bundle: Bundle = .main) -> [KnowledgeArticleDTO] {
        if let cachedArticles {
            return cachedArticles
        }
        let decoded: [KnowledgeArticleDTO] = decodeSeedArray("articles", bundle: bundle)
        cachedArticles = decoded
        return decoded
    }

    func decodeSeedArray<T: Decodable>(_ resourceName: String, bundle: Bundle = .main) -> [T] {
        let url = bundle.url(forResource: resourceName, withExtension: "json", subdirectory: "SeedData")
            ?? bundle.url(forResource: resourceName, withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url) else {
            return []
        }
        let decoder = JSONDecoder()
        return (try? decoder.decode([T].self, from: data)) ?? []
    }

    @MainActor
    func seedIfNeeded(context: ModelContext, bundle: Bundle = .main) throws {
        try seedExercises(context: context, bundle: bundle)
        try seedPrograms(context: context, bundle: bundle)
        try seedFoods(context: context, bundle: bundle)
        try seedRecipes(context: context, bundle: bundle)
        try ensureSettingsExist(context: context)
        try context.save()
    }

    @MainActor
    private func seedExercises(context: ModelContext, bundle: Bundle) throws {
        let existingCount = try context.fetchCount(FetchDescriptor<ExerciseRecord>())
        if existingCount >= 212 { return }

        let existing = try context.fetch(FetchDescriptor<ExerciseRecord>())
        let existingKeys = Set(existing.map(\.key))
        let seedItems: [SeedExerciseDTO] = decodeSeedArray("exercises", bundle: bundle)
        for item in seedItems {
            guard !existingKeys.contains(item.id) else { continue }
            let record = ExerciseRecord()
            record.key = item.id
            record.name = item.name
            record.primaryMuscle = item.primaryMuscle
            record.secondaryMuscles = item.secondaryMuscles
            record.equipment = item.equipment
            record.movementPattern = item.movementPattern
            record.difficulty = item.difficulty
            record.isCompound = item.isCompound
            record.minWeightIncrementKg = item.minWeightIncrementKg
            record.jointStressTags = item.jointStressTags
            record.techniqueSteps = item.techniqueSteps
            record.commonMistakes = item.commonMistakes
            record.safetyNotes = item.safetyNotes
            record.alternativeIds = item.alternativeIds
            record.isCustom = false
            context.insert(record)
        }
    }

    @MainActor
    private func seedPrograms(context: ModelContext, bundle: Bundle) throws {
        let existingCount = try context.fetchCount(FetchDescriptor<WorkoutProgramRecord>())
        if existingCount >= 24 { return }

        let existing = try context.fetch(FetchDescriptor<WorkoutProgramRecord>())
        let existingKeys = Set(existing.map(\.key))
        let allExercises = try context.fetch(FetchDescriptor<ExerciseRecord>())
        let exByKey = Dictionary(uniqueKeysWithValues: allExercises.map { ($0.key, $0) })

        let seedItems: [SeedProgramDTO] = decodeSeedArray("programs", bundle: bundle)
        for item in seedItems {
            guard !existingKeys.contains(item.id) else { continue }
            let record = WorkoutProgramRecord()
            record.key = item.id
            record.name = item.name
            record.programDescription = item.description
            record.rationale = item.rationale
            record.difficulty = item.difficulty
            record.goal = item.goal
            record.splitType = item.splitType
            record.periodizationType = item.periodizationType
            record.durationWeeks = item.durationWeeks
            record.daysPerWeek = item.daysPerWeek
            record.requiredEquipment = item.requiredEquipment
            record.progressionPrinciple = item.progressionPrinciple
            record.adultOnly = item.adultOnly
            record.sourceType = .builtIn
            record.days = item.days.map { day in
                PlannedWorkoutDay(
                    name: day.name,
                    exercises: day.exercises.compactMap { exDTO in
                        let ex = exByKey[exDTO.exerciseId]
                        return PlannedExercise(
                            exerciseKey: exDTO.exerciseId,
                            exerciseName: ex?.name ?? exDTO.exerciseId,
                            primaryMuscle: ex?.primaryMuscle ?? .chest,
                            equipment: ex?.equipment ?? .barbell,
                            warmupSets: exDTO.warmupSets,
                            workingSets: exDTO.workingSets,
                            repMin: exDTO.repMin,
                            repMax: exDTO.repMax,
                            recommendedWeightKg: nil,
                            restSeconds: exDTO.restSeconds,
                            targetRIR: exDTO.targetRIR,
                            supersetGroup: exDTO.supersetGroup
                        )
                    }
                )
            }
            context.insert(record)
        }
    }

    @MainActor
    private func seedFoods(context: ModelContext, bundle: Bundle) throws {
        let existingCount = try context.fetchCount(FetchDescriptor<FoodProductRecord>())
        if existingCount >= 280 { return }

        let existing = try context.fetch(FetchDescriptor<FoodProductRecord>())
        let existingKeys = Set(existing.map(\.key))
        let seedItems: [SeedFoodDTO] = decodeSeedArray("foods_ru", bundle: bundle)
        for item in seedItems {
            guard !existingKeys.contains(item.id) else { continue }
            let record = FoodProductRecord()
            record.key = item.id
            record.name = item.name
            record.category = item.category
            record.kcalPer100g = item.kcalPer100g
            record.proteinPer100g = item.proteinPer100g
            record.fatPer100g = item.fatPer100g
            record.carbsPer100g = item.carbsPer100g
            record.fiberPer100g = item.fiberPer100g
            record.defaultServingGrams = item.defaultServingGrams
            record.defaultServingName = item.defaultServingName
            record.allergens = item.allergens
            record.isVegetarian = item.isVegetarian
            record.isVegan = item.isVegan
            record.isBudgetFriendly = item.isBudgetFriendly
            record.isCustom = false
            record.sourceRaw = "local"
            context.insert(record)
        }
    }

    @MainActor
    private func seedRecipes(context: ModelContext, bundle: Bundle) throws {
        let existingCount = try context.fetchCount(FetchDescriptor<RecipeRecord>())
        if existingCount >= 1066 { return }

        let existing = try context.fetch(FetchDescriptor<RecipeRecord>())
        let existingKeys = Set(existing.map(\.key))
        let seedItems: [SeedRecipeDTO] = decodeSeedArray("recipes", bundle: bundle)
        for item in seedItems {
            guard !existingKeys.contains(item.id) else { continue }
            let record = RecipeRecord()
            record.key = item.id
            record.name = item.name
            record.categories = item.categories
            record.servings = item.servings
            record.prepTimeMinutes = item.prepTimeMinutes
            record.budgetTier = item.budgetTier
            record.ingredients = item.ingredients
            record.steps = item.steps
            record.substitutions = item.substitutions
            record.allergens = item.allergens
            record.dietaryTags = item.dietaryTags
            record.kcalPerServing = item.kcalPerServing
            record.proteinPerServing = item.proteinPerServing
            record.fatPerServing = item.fatPerServing
            record.carbsPerServing = item.carbsPerServing
            record.fiberPerServing = item.fiberPerServing
            record.isMealPrepFriendly = item.isMealPrepFriendly
            record.isCustom = false
            context.insert(record)
        }
    }

    @MainActor
    private func ensureSettingsExist(context: ModelContext) throws {
        let existing = try context.fetch(FetchDescriptor<UserSettingsRecord>())
        if existing.isEmpty {
            context.insert(UserSettingsRecord())
        }
    }
}
