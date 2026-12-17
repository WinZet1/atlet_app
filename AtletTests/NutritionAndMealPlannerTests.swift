import SwiftData
import XCTest
@testable import Atlet

@MainActor
final class NutritionAndMealPlannerTests: XCTestCase {
    private var container: ModelContainer!
    private var recipes: [RecipeRecord] = []

    override func setUp() async throws {
        container = try DataContainerFactory.makeContainer(inMemory: true)
        try SeedDataLoader.shared.seedIfNeeded(context: container.mainContext, bundle: .main)
        recipes = try container.mainContext.fetch(FetchDescriptor<RecipeRecord>())
    }

    func testAdultCalorieCalculationAndTeenSafeMode() {
        let adult = UserProfile()
        adult.age = 27
        adult.gender = .male
        adult.heightCm = 180
        adult.weightKg = 80
        adult.activityLevel = .moderate
        adult.trainingDaysPerWeek = 4
        adult.primaryGoal = .hypertrophy

        let adultTargets = NutritionCalculator.calculateTargets(for: adult, showCaloriesForAdult: true)
        XCTAssertFalse(adultTargets.isMinorSafeMode)
        XCTAssertNotNil(adultTargets.targetKcal)
        XCTAssertGreaterThan(adultTargets.targetKcal ?? 0, 2200)
        XCTAssertNotNil(adultTargets.proteinGrams)

        // Under-18 user must NEVER get calorie deficit or weight-loss targets
        let teen = UserProfile()
        teen.age = 15
        teen.heightCm = 170
        teen.weightKg = 62
        teen.primaryGoal = .bodyRecomposition

        let teenTargets = NutritionCalculator.calculateTargets(for: teen, showCaloriesForAdult: true)
        XCTAssertTrue(teenTargets.isMinorSafeMode)
        XCTAssertNil(teenTargets.targetKcal)
        XCTAssertNil(teenTargets.proteinGrams)
        XCTAssertFalse(teenTargets.teenChecklist.isEmpty)
        XCTAssertGreaterThanOrEqual(teenTargets.waterMilliliters, 1600)
    }

    func testFoodPortionScalingAccuracy() {
        let food = FoodProductRecord()
        food.kcalPer100g = 113
        food.proteinPer100g = 23.6
        food.fatPer100g = 1.9
        food.carbsPer100g = 0.4
        food.fiberPer100g = 0.0

        let macros = NutritionCalculator.macrosForGrams(food: food, grams: 150)
        XCTAssertEqual(macros.kcal, 169.5, accuracy: 0.2)
        XCTAssertEqual(macros.protein, 35.4, accuracy: 0.2)
    }

    func testMealPlannerRespectsAllergiesAndBuildsShoppingList() {
        XCTAssertGreaterThanOrEqual(recipes.count, 100)

        let profile = UserProfile()
        profile.age = 25
        profile.allergies = [.peanuts, .fish]
        profile.mealCountPerDay = 4

        let weekPlan = MealPlanGenerator.generateWeeklyPlan(
            profile: profile,
            recipes: recipes,
            preferredIngredients: ["Творог"],
            maxPrepTimeMinutes: 60
        )

        XCTAssertEqual(weekPlan.count, 7)
        let recipeMap = Dictionary(uniqueKeysWithValues: recipes.map { ($0.key, $0) })

        for day in weekPlan {
            XCTAssertEqual(day.entries.count, 4)
            for entry in day.entries {
                if let rec = recipeMap[entry.recipeKey] {
                    XCTAssertFalse(rec.allergens.contains(.peanuts))
                    XCTAssertFalse(rec.allergens.contains(.fish))
                }
            }
        }

        let shopping = MealPlanGenerator.aggregateShoppingList(from: weekPlan)
        XCTAssertFalse(shopping.isEmpty)
    }
}
