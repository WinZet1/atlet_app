import SwiftData
import XCTest
@testable import Atlet

@MainActor
final class NativeV2FeaturesTests: XCTestCase {
    private var container: ModelContainer!
    private var foods: [FoodProductRecord] = []
    private var recipes: [RecipeRecord] = []

    override func setUp() async throws {
        container = try DataContainerFactory.makeContainer(inMemory: true)
        try SeedDataLoader.shared.seedIfNeeded(context: container.mainContext, bundle: .main)
        SeedMediaCatalog.shared.preloadIfNeeded(bundle: .main)
        foods = try container.mainContext.fetch(FetchDescriptor<FoodProductRecord>())
        recipes = try container.mainContext.fetch(FetchDescriptor<RecipeRecord>())
    }

    func testAnatomyAtlasAndSVGParserLoadAllMuscleGroups() {
        let maleFront = AnatomyAtlasLoader.shared.atlas(gender: .male, isBack: false, bundle: .main)
        let maleBack = AnatomyAtlasLoader.shared.atlas(gender: .male, isBack: true, bundle: .main)
        let femaleFront = AnatomyAtlasLoader.shared.atlas(gender: .female, isBack: false, bundle: .main)
        let femaleBack = AnatomyAtlasLoader.shared.atlas(gender: .female, isBack: true, bundle: .main)

        XCTAssertNotNil(maleFront)
        XCTAssertNotNil(maleBack)
        XCTAssertNotNil(femaleFront)
        XCTAssertNotNil(femaleBack)

        XCTAssertNotNil(maleFront?.muscles[.chest])
        XCTAssertNotNil(maleFront?.muscles[.quads])
        XCTAssertNotNil(maleBack?.muscles[.lats])
        XCTAssertNotNil(maleBack?.muscles[.glutes])

        let parsedSample = SVGPathParser.parse("M 10 10 L 50 10 A 20 20 0 0150 50 Z")
        XCTAssertFalse(parsedSample.isEmpty)
    }

    func testMediaCatalogResolvesExerciseAndRecipeMedia() {
        let exMedia = SeedMediaCatalog.shared.exerciseMedia(forKey: "bench_press_barbell")
        XCTAssertNotNil(exMedia.start)
        XCTAssertNotNil(exMedia.end)

        let recMeta = SeedMediaCatalog.shared.recipeMeta(forKey: "rec_oatmeal_protein_banana")
        XCTAssertNotNil(recMeta)
        XCTAssertNotNil(recMeta?.dishImage)
        XCTAssertGreaterThan(recMeta?.totalWeightGrams ?? 0, 0)
    }

    func testFoodVisionDensityDistributionMatchesTotalGrams() {
        let compA = RecognizedFoodComponent(
            name: "Куриная грудка",
            foodKey: nil,
            taxonomyId: "chicken",
            confidence: 0.8,
            grams: 100,
            areaFraction: 0.5,
            densityGPerCm3: 1.08,
            typicalHeightCm: 2.6,
            shapeFactor: 0.9,
            boundingBoxNormalized: .zero,
            kcalPer100g: 165,
            proteinPer100g: 31,
            fatPer100g: 3.6,
            carbsPer100g: 0,
            fiberPer100g: 0,
            cookingMethod: .grilled,
            alternatives: [],
            confusableWith: []
        )
        let compB = RecognizedFoodComponent(
            name: "Листья салата",
            foodKey: nil,
            taxonomyId: "salad",
            confidence: 0.8,
            grams: 100,
            areaFraction: 0.5,
            densityGPerCm3: 0.30,
            typicalHeightCm: 1.5,
            shapeFactor: 0.6,
            boundingBoxNormalized: .zero,
            kcalPer100g: 20,
            proteinPer100g: 1.2,
            fatPer100g: 0.2,
            carbsPer100g: 3.0,
            fiberPer100g: 1.5,
            cookingMethod: .raw,
            alternatives: [],
            confusableWith: []
        )

        let distributed = FoodVisionEngine.distributeMass(components: [compA, compB], totalGrams: 400)
        XCTAssertEqual(distributed.count, 2)
        let total = distributed.reduce(0.0) { $0 + $1.grams }
        XCTAssertEqual(total, 400, accuracy: 0.5)
        XCTAssertGreaterThan(distributed[0].grams, distributed[1].grams * 3.0)
    }

    func testNutritionLabelOCRParserExtractsRussianMacros() {
        let sampleLabel = """
        Творог 5%
        Пищевая ценность на 100 г продукта:
        Белки 17,2 г
        Жиры 5 г
        Углеводы 1.8 г
        Энергетическая ценность 121 ккал
        Масса нетто 200 г
        """
        let parsed = FoodVisionEngine.parseNutritionLabelText(sampleLabel)
        XCTAssertEqual(parsed.kcalPer100g ?? 0, 121, accuracy: 0.1)
        XCTAssertEqual(parsed.proteinPer100g ?? 0, 17.2, accuracy: 0.1)
        XCTAssertEqual(parsed.fatPer100g ?? 0, 5.0, accuracy: 0.1)
        XCTAssertEqual(parsed.carbsPer100g ?? 0, 1.8, accuracy: 0.1)
        XCTAssertEqual(parsed.netWeightGrams ?? 0, 200, accuracy: 0.1)
    }

    func testMealTextDescriptionAndCookingTimerAndFridgeChef() {
        let parsedMeal = FoodVisionEngine.parseMealTextDescription("200г гречки и 150г куриной грудки", foods: foods)
        XCTAssertEqual(parsedMeal.count, 2)
        XCTAssertEqual(parsedMeal[0].grams, 200, accuracy: 0.1)
        XCTAssertEqual(parsedMeal[1].grams, 150, accuracy: 0.1)

        XCTAssertEqual(CookingTimerExtractor.extractSeconds(from: "Тушите на слабом огне 15 минут"), 900)

        let fridge = [FridgeIngredientItem(name: "Овсяные хлопья", grams: 200), FridgeIngredientItem(name: "Банан", grams: 150)]
        let matches = FridgeChefEngine.matchRecipes(recipes: recipes, fridgeItems: fridge, allergies: [.peanuts])
        XCTAssertFalse(matches.isEmpty)
        XCTAssertFalse(matches.contains { $0.recipe.allergens.contains(.peanuts) })
    }

    func testTransferCodeBackupRoundTrip() throws {
        let profile = UserProfile()
        profile.name = "Тест Перенос"
        profile.age = 27
        profile.hasCompletedOnboarding = true
        container.mainContext.insert(profile)
        try container.mainContext.save()

        let code = try BackupService.exportTransferCode(context: container.mainContext)
        XCTAssertTrue(code.hasPrefix("ATLET1G:") || code.hasPrefix("ATLET1J:"))

        let target = try DataContainerFactory.makeContainer(inMemory: true)
        try BackupService.importTransferCode(code, context: target.mainContext)
        let restored = try target.mainContext.fetch(FetchDescriptor<UserProfile>())
        XCTAssertEqual(restored.first?.name, "Тест Перенос")
    }
}
