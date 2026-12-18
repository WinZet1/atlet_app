import Foundation

enum MealPlanGenerator {
    static func generateDayPlan(
        profile: UserProfile,
        recipes: [RecipeRecord],
        preferredIngredients: [String] = [],
        maxPrepTimeMinutes: Int = 60,
        dayTitle: String = "День 1",
        excludingRecipeKeys: Set<String> = []
    ) -> MealPlanDay {
        let filtered = filterRecipes(
            recipes: recipes,
            profile: profile,
            maxPrepTimeMinutes: maxPrepTimeMinutes
        )
        let pool = filtered.isEmpty ? recipes : filtered
        let isMinor = profile.isMinor

        let slots: [MealSlot]
        switch profile.mealCountPerDay {
        case ...3: slots = [.breakfast, .lunch, .dinner]
        case 4: slots = [.breakfast, .lunch, .dinner, .snack]
        default: slots = [.breakfast, .lunch, .snack, .dinner, .snack]
        }

        let targets = NutritionCalculator.calculateTargets(for: profile, showCaloriesForAdult: true)
        let dailyKcalTarget = targets.targetKcal ?? 2200

        var entries: [MealPlanEntryItem] = []
        var usedKeys = excludingRecipeKeys

        for slot in slots {
            let slotCategory: RecipeCategory
            switch slot {
            case .breakfast: slotCategory = .breakfast
            case .lunch: slotCategory = .lunch
            case .dinner: slotCategory = .dinner
            case .snack: slotCategory = .snack
            }

            let candidates = pool.filter { rec in
                (rec.categories.contains(slotCategory) || (slot == .snack && (rec.categories.contains(.smoothie) || rec.categories.contains(.dessert))))
            }
            let effectiveCandidates = candidates.isEmpty ? pool : candidates
            let fresh = effectiveCandidates.filter { !usedKeys.contains($0.key) }
            let finalPool = fresh.isEmpty ? effectiveCandidates : fresh

            if let picked = pickBestRecipe(
                from: finalPool,
                preferredIngredients: preferredIngredients,
                isMinor: isMinor,
                slot: slot,
                dailyKcalTarget: dailyKcalTarget,
                slotCount: slots.count
            ) {
                usedKeys.insert(picked.key)
                let servings = isMinor ? 1.0 : recommendedServings(for: picked, slot: slot, dailyKcalTarget: dailyKcalTarget, slotCount: slots.count)
                entries.append(
                    MealPlanEntryItem(
                        slot: slot,
                        recipeKey: picked.key,
                        title: picked.name,
                        servings: servings,
                        kcal: (picked.kcalPerServing * servings).rounded(),
                        protein: (picked.proteinPerServing * servings * 10).rounded() / 10,
                        fat: (picked.fatPerServing * servings * 10).rounded() / 10,
                        carbs: (picked.carbsPerServing * servings * 10).rounded() / 10,
                        fiber: (picked.fiberPerServing * servings * 10).rounded() / 10,
                        prepTimeMinutes: picked.prepTimeMinutes,
                        ingredients: picked.ingredients.map {
                            RecipeIngredientItem(
                                foodId: $0.foodId,
                                foodName: $0.foodName,
                                grams: ($0.grams / Double(max(1, picked.servings)) * servings).rounded()
                            )
                        }
                    )
                )
            }
        }

        return MealPlanDay(dayTitle: dayTitle, entries: entries)
    }

    static func generateWeeklyPlan(
        profile: UserProfile,
        recipes: [RecipeRecord],
        preferredIngredients: [String] = [],
        maxPrepTimeMinutes: Int = 60
    ) -> [MealPlanDay] {
        let dayNames = ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]
        var recentKeys: Set<String> = []
        var days: [MealPlanDay] = []

        for (index, name) in dayNames.enumerated() {
            let day = generateDayPlan(
                profile: profile,
                recipes: recipes,
                preferredIngredients: preferredIngredients,
                maxPrepTimeMinutes: maxPrepTimeMinutes,
                dayTitle: name,
                excludingRecipeKeys: recentKeys
            )
            days.append(day)
            for e in day.entries {
                recentKeys.insert(e.recipeKey)
            }
            if index % 2 == 1 {
                recentKeys.removeAll()
            }
        }
        return days
    }

    static func aggregateShoppingList(from days: [MealPlanDay]) -> [(name: String, grams: Double)] {
        var totals: [String: Double] = [:]
        for day in days {
            for entry in day.entries {
                for ing in entry.ingredients {
                    totals[ing.foodName, default: 0] += ing.grams
                }
            }
        }
        return totals.map { (name: $0.key, grams: $0.value.rounded()) }.sorted { $0.name < $1.name }
    }

    // MARK: - Helpers

    static func filterRecipes(
        recipes: [RecipeRecord],
        profile: UserProfile,
        maxPrepTimeMinutes: Int
    ) -> [RecipeRecord] {
        let userAllergies = Set(profile.allergies)
        let prefs = Set(profile.dietaryPreferences)

        return recipes.filter { rec in
            guard rec.prepTimeMinutes <= maxPrepTimeMinutes else { return false }
            guard userAllergies.isDisjoint(with: Set(rec.allergens)) else { return false }
            guard rec.budgetTier.rank <= profile.budgetTier.rank else { return false }

            if prefs.contains(.vegan) && !rec.dietaryTags.contains(.vegan) { return false }
            if prefs.contains(.vegetarian) && !rec.dietaryTags.contains(.vegetarian) { return false }
            if prefs.contains(.glutenFree) && !rec.dietaryTags.contains(.glutenFree) { return false }
            if prefs.contains(.lactoseFree) && !rec.dietaryTags.contains(.lactoseFree) { return false }
            return true
        }
    }

    private static func pickBestRecipe(
        from candidates: [RecipeRecord],
        preferredIngredients: [String],
        isMinor: Bool,
        slot: MealSlot,
        dailyKcalTarget: Double,
        slotCount: Int
    ) -> RecipeRecord? {
        guard !candidates.isEmpty else { return nil }
        let cleanPrefs = preferredIngredients
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }

        let targetSlotKcal = dailyKcalTarget / Double(max(1, slotCount))

        return candidates.max { a, b in
            score(a, prefs: cleanPrefs, isMinor: isMinor, targetKcal: targetSlotKcal, slot: slot)
            < score(b, prefs: cleanPrefs, isMinor: isMinor, targetKcal: targetSlotKcal, slot: slot)
        }
    }

    private static func score(
        _ rec: RecipeRecord,
        prefs: [String],
        isMinor: Bool,
        targetKcal: Double,
        slot: MealSlot
    ) -> Double {
        var s = 0.0
        // Leftover / available ingredient bonus
        if !prefs.isEmpty {
            let matches = rec.ingredients.filter { ing in
                prefs.contains { p in ing.foodName.lowercased().contains(p) }
            }.count
            s += Double(matches) * 35.0
        }

        if rec.isFavorite { s += 15.0 }
        if rec.proteinPerServing >= 22 { s += 10.0 }
        if isMinor {
            // For minors prioritize wholesome main meals and fiber variety without restricting calories
            if rec.kcalPerServing >= 300 && slot != .snack { s += 12.0 }
            if rec.fiberPerServing >= 4.0 { s += 8.0 }
        } else {
            let diff = abs(rec.kcalPerServing - targetKcal)
            s += max(0, 20.0 - diff / 30.0)
        }
        return s
    }

    private static func recommendedServings(
        for recipe: RecipeRecord,
        slot: MealSlot,
        dailyKcalTarget: Double,
        slotCount: Int
    ) -> Double {
        let share: Double
        switch slot {
        case .breakfast: share = 0.25
        case .lunch: share = 0.35
        case .dinner: share = 0.28
        case .snack: share = 0.12
        }
        let targetSlotKcal = dailyKcalTarget * share
        guard recipe.kcalPerServing > 80 else { return 1.0 }
        let ratio = targetSlotKcal / recipe.kcalPerServing
        let rounded = (ratio * 2).rounded() / 2.0
        let _ = slotCount
        return min(2.0, max(1.0, rounded))
    }
}
