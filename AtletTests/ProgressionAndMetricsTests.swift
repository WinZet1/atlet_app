import SwiftData
import XCTest
@testable import Atlet

@MainActor
final class ProgressionAndMetricsTests: XCTestCase {
    private var container: ModelContainer!
    private var catalog: [ExerciseRecord] = []

    override func setUp() async throws {
        container = try DataContainerFactory.makeContainer(inMemory: true)
        try SeedDataLoader.shared.seedIfNeeded(context: container.mainContext, bundle: .main)
        catalog = try container.mainContext.fetch(FetchDescriptor<ExerciseRecord>())
    }

    func testDoubleProgressionHoldThenSuggestIncreaseWithConfirmation() {
        let session = WorkoutSessionRecord()
        session.finishedAt = Date().addingTimeInterval(-86400 * 2)
        session.exercises = [
            PerformedExercise(
                exerciseKey: "bench_press_barbell",
                exerciseName: "Жим штанги лёжа",
                primaryMuscle: .chest,
                equipment: .barbell,
                sets: [
                    PerformedSet(setNumber: 1, weightKg: 55, reps: 8, rir: 2, isCompleted: true),
                    PerformedSet(setNumber: 2, weightKg: 55, reps: 7, rir: 2, isCompleted: true),
                    PerformedSet(setNumber: 3, weightKg: 55, reps: 7, rir: 1, isCompleted: true),
                ]
            )
        ]

        let holdRec = ProgressionAnalyzer.analyze(
            exerciseKey: "bench_press_barbell",
            targetRepMin: 6,
            targetRepMax: 8,
            targetWorkingSets: 3,
            minWeightStepKg: 2.5,
            recentSessions: [session],
            isMinor: false,
            progressionMode: .doubleProgression
        )

        if case .increaseReps = holdRec.action {
            XCTAssertFalse(holdRec.requiresUserConfirmation)
        } else {
            XCTFail("Expected rep increase recommendation while below 8,8,8")
        }

        // Now all sets hit 8 reps with RIR >= 2
        session.exercises[0].sets = [
            PerformedSet(setNumber: 1, weightKg: 55, reps: 8, rir: 2, isCompleted: true),
            PerformedSet(setNumber: 2, weightKg: 55, reps: 8, rir: 2, isCompleted: true),
            PerformedSet(setNumber: 3, weightKg: 55, reps: 8, rir: 2, isCompleted: true),
        ]

        let upRec = ProgressionAnalyzer.analyze(
            exerciseKey: "bench_press_barbell",
            targetRepMin: 6,
            targetRepMax: 8,
            targetWorkingSets: 3,
            minWeightStepKg: 2.5,
            recentSessions: [session],
            isMinor: false,
            progressionMode: .doubleProgression
        )

        XCTAssertTrue(upRec.requiresUserConfirmation)
        if case .increaseWeight(let newWeightKg, let stepKg) = upRec.action {
            XCTAssertEqual(stepKg, 2.5, accuracy: 0.01)
            XCTAssertEqual(newWeightKg, 57.5, accuracy: 0.01)
        } else {
            XCTFail("Expected weight increase recommendation")
        }
    }

    func testEstimated1RMAndTonnageCalculations() {
        let e1rmLowReps = StrengthMetricsCalculator.estimated1RM(weightKg: 100, reps: 5)
        XCTAssertGreaterThan(e1rmLowReps.epleyKg, 115)
        XCTAssertNotNil(e1rmLowReps.brzyckiKg)

        let e1rmHighReps = StrengthMetricsCalculator.estimated1RM(weightKg: 60, reps: 15)
        XCTAssertNil(e1rmHighReps.brzyckiKg)
        XCTAssertTrue(e1rmHighReps.reliabilityNote.contains("Пониженная"))

        let ex = PerformedExercise(
            exerciseKey: "squat",
            exerciseName: "Присед",
            primaryMuscle: .quads,
            equipment: .barbell,
            sets: [
                PerformedSet(setNumber: 1, setType: .warmup, weightKg: 40, reps: 10, isCompleted: true),
                PerformedSet(setNumber: 1, setType: .working, weightKg: 100, reps: 5, isCompleted: true),
                PerformedSet(setNumber: 2, setType: .working, weightKg: 100, reps: 5, isCompleted: false),
            ]
        )
        // Only completed working sets count towards tonnage
        let tonnage = StrengthMetricsCalculator.sessionTonnage(exercises: [ex])
        XCTAssertEqual(tonnage, 500.0, accuracy: 0.01)
    }

    func testSmartExerciseSubstitutionDoesNotAutoTransferDifferentEquipmentWeight() throws {
        guard let bench = catalog.first(where: { $0.key == "bench_press_barbell" }) else {
            XCTFail("Missing bench_press_barbell in seed catalog")
            return
        }

        let suggestions = ExerciseSubstitutionEngine.suggestAlternatives(
            for: bench,
            catalog: catalog,
            availableEquipment: [.dumbbell, .machine],
            limitations: [],
            strictEquipmentFilter: true
        )

        XCTAssertFalse(suggestions.isEmpty)
        XCTAssertTrue(suggestions.allSatisfy { $0.shouldResetWeight })
        XCTAssertTrue(suggestions.contains { $0.exercise.key == "bench_press_dumbbell" })
    }
}
