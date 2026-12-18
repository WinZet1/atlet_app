import SwiftData
import XCTest
@testable import Atlet

@MainActor
final class OfflineAndDataIntegrityTests: XCTestCase {
    func testAllSeedDataLoadsOfflineWithValidCounts() throws {
        let container = try DataContainerFactory.makeContainer(inMemory: true)
        try SeedDataLoader.shared.seedIfNeeded(context: container.mainContext, bundle: .main)

        let exercises = try container.mainContext.fetch(FetchDescriptor<ExerciseRecord>())
        let programs = try container.mainContext.fetch(FetchDescriptor<WorkoutProgramRecord>())
        let foods = try container.mainContext.fetch(FetchDescriptor<FoodProductRecord>())
        let recipes = try container.mainContext.fetch(FetchDescriptor<RecipeRecord>())
        let articles = SeedDataLoader.shared.loadArticles(bundle: .main)

        XCTAssertGreaterThanOrEqual(exercises.count, 200)
        XCTAssertGreaterThanOrEqual(programs.count, 20)
        XCTAssertGreaterThanOrEqual(foods.count, 250)
        XCTAssertGreaterThanOrEqual(recipes.count, 1000)
        XCTAssertGreaterThanOrEqual(articles.count, 15)
    }

    func testOpenFoodFactsResponseDecodingAndErrorHandling() throws {
        let validJSON = """
        {
          "status": 1,
          "product": {
            "code": "460000000001",
            "product_name_ru": "Творог 5%",
            "brands": "Тест",
            "nutriments": {
              "energy-kcal_100g": 121,
              "proteins_100g": 17.2,
              "fat_100g": 5.0,
              "carbohydrates_100g": 1.8,
              "fiber_100g": 0.0
            }
          }
        }
        """.data(using: .utf8)!

        let product = try OpenFoodFactsClient.decodeSingleProductResponse(data: validJSON, barcode: "460000000001")
        XCTAssertEqual(product.name, "Творог 5%")
        XCTAssertEqual(product.kcalPer100g, 121, accuracy: 0.01)

        let missingJSON = """
        { "status": 0 }
        """.data(using: .utf8)!

        XCTAssertThrowsError(try OpenFoodFactsClient.decodeSingleProductResponse(data: missingJSON, barcode: "000"))
    }

    func testBackupExportAndImportRoundTrip() throws {
        let source = try DataContainerFactory.makeContainer(inMemory: true)
        let profile = UserProfile()
        profile.name = "Иван"
        profile.age = 29
        profile.weightKg = 82
        profile.hasCompletedOnboarding = true
        source.mainContext.insert(profile)

        let session = WorkoutSessionRecord()
        session.programNameSnapshot = "Тест"
        session.dayName = "День А"
        session.totalVolumeKg = 2400
        source.mainContext.insert(session)
        try source.mainContext.save()

        let data = try BackupService.exportBackupData(context: source.mainContext)

        let target = try DataContainerFactory.makeContainer(inMemory: true)
        try BackupService.importBackupData(data, context: target.mainContext)

        let importedProfiles = try target.mainContext.fetch(FetchDescriptor<UserProfile>())
        let importedSessions = try target.mainContext.fetch(FetchDescriptor<WorkoutSessionRecord>())
        XCTAssertEqual(importedProfiles.first?.name, "Иван")
        XCTAssertEqual(importedSessions.first?.totalVolumeKg ?? 0, 2400, accuracy: 0.01)
    }

    func testWidgetSnapshotSerialization() {
        var snap = WidgetSnapshot()
        snap.activeProgramName = "Верх / Низ"
        snap.workoutsThisWeek = 3
        snap.latestPRValue = "100 кг × 5"
        WidgetSnapshotStore.save(snap)

        let loaded = WidgetSnapshotStore.load()
        XCTAssertEqual(loaded.activeProgramName, "Верх / Низ")
        XCTAssertEqual(loaded.workoutsThisWeek, 3)
        XCTAssertEqual(loaded.latestPRValue, "100 кг × 5")
    }
}
