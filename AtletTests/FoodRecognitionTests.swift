import SwiftData
import UIKit
import XCTest
@testable import Atlet

@MainActor
final class FoodRecognitionTests: XCTestCase {
    private func products() throws -> [FoodProductRecord] {
        let seeds: [SeedFoodDTO] = SeedDataLoader.shared.decodeSeedArray("foods_ru")
        XCTAssertEqual(seeds.count, 280)
        return seeds.map { seed in
            let record = FoodProductRecord()
            record.key = seed.id
            record.name = seed.name
            record.kcalPer100g = seed.kcalPer100g
            record.proteinPer100g = seed.proteinPer100g
            record.fatPer100g = seed.fatPer100g
            record.carbsPer100g = seed.carbsPer100g
            record.fiberPer100g = seed.fiberPer100g
            record.defaultServingGrams = seed.defaultServingGrams
            return record
        }
    }

    func testEveryFoodClassResolvesAndMixedDishesUseAllIngredients() throws {
        let catalog = FoodCatalog(foods: try products())
        XCTAssertEqual(catalog.dishes.count, 352)
        for item in catalog.dishes.values {
            let row = try XCTUnwrap(catalog.dish(item.id, grams: 250), item.id)
            XCTAssertGreaterThanOrEqual(row.kcal, 0)
            XCTAssertEqual(row.foodKey, item.foodId)
            let parts = catalog.ingredientList(for: item.id, grams: 250)
            XCTAssertEqual(parts.reduce(0) { $0 + $1.grams }, 250, accuracy: 0.01, item.id)
            XCTAssertEqual(parts.reduce(0) { $0 + $1.kcal }, row.kcal, accuracy: 1.5, item.id)
        }
        let pizza = try XCTUnwrap(catalog.dish("pizza", grams: 100))
        XCTAssertNil(pizza.foodKey)
        XCTAssertEqual(pizza.kcal, try XCTUnwrap(catalog.products["pizza_dough"]).kcal * 0.52
            + (try XCTUnwrap(catalog.products["cheese_mozzarella_light"])).kcal * 0.28
            + (try XCTUnwrap(catalog.products["tomato_paste"])).kcal * 0.2, accuracy: 0.1)
        XCTAssertEqual(catalog.dish("banana", grams: 145)?.foodKey, "banana_peeled")
        XCTAssertNil(catalog.lookup("неизвестный ксенопродукт"))
    }

    func testEditsMassMemoryAndDiaryStayInSync() throws {
        let catalog = FoodCatalog(foods: try products())
        let rice = try XCTUnwrap(catalog.products["white_rice_cooked"]).component(grams: 160)
        let oil = try XCTUnwrap(catalog.products["olive_oil"]).component(grams: 5)
        var value = FoodVisionEngine.emptyResult(grams: 0, note: "")
        XCTAssertFalse(value.canLog)
        value.add(rice)
        value.add(oil)
        value.setWeight(330)
        XCTAssertEqual(value.components.map(\.grams), [320, 10])
        let pizza = try XCTUnwrap(catalog.dish("pizza", grams: 80))
        value.change(rice.id, to: [pizza])
        value.change(rice.id, to: [])
        XCTAssertEqual(value.totalWeight, 90)
        let memory = PersonalFoodMemoryItem(dishName: value.dishTitle, components: value.memoryComponents)
        let recalled = catalog.restored(memory, grams: 90)
        XCTAssertEqual(recalled.map(\.kcal), value.components.map(\.kcal))
        let rows = value.makeEntries(dayKey: "2025-04-03", slot: .breakfast)
        XCTAssertTrue(rows.allSatisfy { $0.mealSlot == .breakfast && $0.dateDayKey == "2025-04-03" })
        XCTAssertEqual(rows.reduce(0) { $0 + $1.kcal }, value.totalKcal)
        let tiny = FoodVisionEngine.rescale(Array(repeating: rice, count: 7), to: 3.4)
        XCTAssertEqual(tiny.reduce(0) { $0 + $1.grams }, 3.4, accuracy: 0.001)
        XCTAssertTrue(tiny.allSatisfy { $0.grams > 0 })
        XCTAssertTrue(FoodVisionEngine.rescale([oil], to: .infinity).isEmpty)
    }

    func testTextWeightUnitsAndUnknownProducts() throws {
        let foods = try products()
        let rows = FoodVisionEngine.parseMealTextDescription("0,2 кг гречки и 125,5 г куриной грудки + творог 5% 100 г", foods: foods)
        XCTAssertEqual(rows.map(\.grams), [200, 125.5, 100])
        XCTAssertEqual(rows.first?.foodKey, "buckwheat_cooked")
        XCTAssertEqual(rows.dropFirst().first?.foodKey, "chicken_breast_cooked")
        XCTAssertEqual(rows.last?.foodKey, "tvorog_5")
        var unknown = FoodVisionEngine.emptyResult(grams: 0, note: "")
        let x = FoodVisionEngine.parseMealTextDescription("абракадабра 50 г", foods: foods)
        unknown.add(try XCTUnwrap(x.first))
        XCTAssertFalse(unknown.canLog)
        XCTAssertTrue(unknown.makeEntries(dayKey: "2025-04-03", slot: .dinner).isEmpty)
    }

    func testLabelWeightIsIndependentOfServingAndEnergyUnits() throws {
        let label = FoodVisionEngine.parseNutritionLabelText("""
            Йогурт
            Пищевая ценность на 100 г
            Энергетическая ценность 418 кДж / 100 ккал
            Белки 3,5 г
            Жиры 2 г
            Углеводы 17 г
            """)
        XCTAssertNil(label.netWeightGrams)
        XCTAssertEqual(label.kcalPer100g, 100)
        var draft = LabelDraft(label)
        draft.portion = "150"
        let row = try XCTUnwrap(draft.entry(dayKey: "2025-03-01", slot: .snack))
        XCTAssertEqual(row.kcal, 150)
        XCTAssertEqual(row.protein, 5.3, accuracy: 0.01)
        draft.protein = "н/д"
        XCTAssertNil(draft.values)
        let serving = FoodVisionEngine.parseNutritionLabelText("Serving size 30 g\nProtein 9 g\nTotal Fat 2 g\nTotal Carbohydrate 10 g\nCalories 94")
        XCTAssertEqual(serving.referenceGrams, 30)
        var single = LabelDraft(serving)
        single.portion = "60"
        XCTAssertEqual(single.entry(dayKey: "", slot: .snack)?.kcal, 188)
    }

    func testCloudSchemaUsesValidatedIngredientKeysAndKeepsThePortion() throws {
        XCTAssertNil(FoodCloudClient.endpoint("http://example.org"))
        XCTAssertNil(FoodCloudClient.endpoint("https://user:password@example.org"))
        XCTAssertEqual(FoodCloudClient.endpoint("https://example.org/")?.path, "/api/food/analyze-photo")
        let local = FoodVisionEngine.emptyResult(grams: 300, note: "")
        let catalog = FoodCatalog(foods: try products())
        let data = Data("""
        {"dishName":"Гречка с грудкой","ingredients":[
          {"nameRu":"Гречка","matchedFoodId":"buckwheat_cooked","grams":100},
          {"nameRu":"Курица","canonicalFoodIdHint":"chicken_breast_cooked","grams":50}
        ]}
        """.utf8)
        let result = try FoodCloudClient.decode(data, local: local, catalog: catalog)
        XCTAssertEqual(result.components.map(\.grams), [200, 100])
        XCTAssertEqual(result.components.map(\.foodKey), ["buckwheat_cooked", "chicken_breast_cooked"])
        XCTAssertEqual(result.modeUsed, .hybrid)
        for invalid in [
            #"{"dishName":"А","ingredients":[]}"#,
            #"{"dishName":"Б","ingredients":[{"nameRu":"фыва","grams":-3}]}"#,
            #"{"dishName":"В","ingredients":[{"nameRu":"фыва","grams":20}]}"#,
            #"{"dishName":"Г","isBlurryOrUnreadable":true,"ingredients":[{"nameRu":"Рис","grams":200}]}"#
        ] {
            XCTAssertThrowsError(try FoodCloudClient.decode(Data(invalid.utf8), local: local, catalog: catalog))
        }
    }

    func testBundledCoreMLOnPhotographsAndNegativeControls() async throws {
        let samples: [(String, String?)] = [
            ("recipes/dish_pizza_margherita.jpg", "pizza"),
            ("recipes/dish_sushi_platter.jpg", "sushi_rolls"),
            ("recipes/dish_burger_tzatziki.jpg", "burger"),
            ("recipes/dish_omelet_spinach.jpg", "omelet"),
            ("recipes/dish_pasta_bolognese.jpg", "spaghetti_bolognese"),
            ("programs/cover_strength.jpg", nil),
            ("programs/cover_beginner.jpg", nil)
        ]
        for (file, expected) in samples {
            let url = try XCTUnwrap(RetinaImageLoader.resolveBundleURL(for: file))
            let image = try XCTUnwrap(UIImage(contentsOfFile: url.path)?.cgImage)
            let start = Date()
            let prediction = try await FoodImageClassifier.shared.predict(image)
            print("Atlet photo test", file, prediction.ids, prediction.similarity, prediction.margin,
                  "seconds", Date().timeIntervalSince(start))
            if let expected {
                XCTAssertTrue(prediction.ids.prefix(3).contains(expected), file)
                let data = FoodImageClassifier.signature(prediction.embedding)
                let saved = PersonalFoodMemoryItem(dishName: expected, featurePrintData: data, components: [])
                XCTAssertEqual(FoodImageClassifier.recalled(prediction.embedding, from: [saved])?.dishName, expected)
            } else {
                XCTAssertTrue(prediction.ids.isEmpty, file)
            }
        }
        let black = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256)).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 256, height: 256))
        }
        let rejected = try await FoodVisionEngine.analyzeFoodPhoto(
            image: black, totalGrams: 300, catalog: FoodCatalog(foods: try products()), personalMemory: [],
            mode: .offline, cloudConsent: false, backendURL: "", apiToken: nil
        )
        XCTAssertFalse(rejected.canLog)
        XCTAssertNotNil(rejected.imageQualityNote)
    }
}
