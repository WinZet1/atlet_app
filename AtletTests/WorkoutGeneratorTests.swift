import SwiftData
import XCTest
@testable import Atlet

@MainActor
final class WorkoutGeneratorTests: XCTestCase {
    private var container: ModelContainer!
    private var catalog: [ExerciseRecord] = []

    override func setUp() async throws {
        container = try DataContainerFactory.makeContainer(inMemory: true)
        try SeedDataLoader.shared.seedIfNeeded(context: container.mainContext, bundle: Bundle(for: Self.self))
        // Fallback to main bundle if test bundle doesn't contain SeedData directly
        if (try container.mainContext.fetch(FetchDescriptor<ExerciseRecord>())).isEmpty {
            try SeedDataLoader.shared.seedIfNeeded(context: container.mainContext, bundle: .main)
        }
        catalog = try container.mainContext.fetch(FetchDescriptor<ExerciseRecord>())
    }

    func testGeneratesProgramsAcrossTwoToSixDaysAndRespectsLimitations() throws {
        XCTAssertGreaterThanOrEqual(catalog.count, 200)

        for days in 2...6 {
            let profile = UserProfile()
            profile.age = 26
            profile.experienceLevel = .intermediate
            profile.fitnessLevel = .intermediate
            profile.trainingDaysPerWeek = days
            profile.sessionDurationMinutes = 65
            profile.availableEquipment = [.barbell, .dumbbell, .cable, .machine]
            profile.limitations = [.lowerBack]
            profile.primaryGoal = .hypertrophy

            let program = WorkoutProgramGenerator.generateProgram(
                request: ProgramGenerationRequest(profile: profile),
                catalog: catalog
            )

            XCTAssertEqual(program.days.count, days)
            XCTAssertFalse(program.rationale.isEmpty)

            let catalogByKey = Dictionary(uniqueKeysWithValues: catalog.map { ($0.key, $0) })
            for day in program.days {
                XCTAssertFalse(day.exercises.isEmpty)
                for ex in day.exercises {
                    if let record = catalogByKey[ex.exerciseKey] {
                        XCTAssertFalse(record.jointStressTags.contains(.lowerBack), "Should exclude lower-back stressing exercise \(record.name)")
                        XCTAssertTrue(profile.availableEquipment.contains(record.equipment))
                    }
                }
            }
        }
    }

    func testMinorSafetyCapsDaysAndPreservesReserve() throws {
        let teen = UserProfile()
        teen.age = 16
        teen.experienceLevel = .intermediate
        teen.fitnessLevel = .intermediate
        teen.trainingDaysPerWeek = 6
        teen.primaryGoal = .bodyRecomposition // should be sanitized for minor
        teen.availableEquipment = Equipment.allCases

        let program = WorkoutProgramGenerator.generateProgram(
            request: ProgramGenerationRequest(profile: teen),
            catalog: catalog
        )

        XCTAssertLessThanOrEqual(program.days.count, 4)
        XCTAssertNotEqual(program.goal, .bodyRecomposition)
        for day in program.days {
            for ex in day.exercises {
                XCTAssertGreaterThanOrEqual(ex.targetRIR, 2)
            }
        }
    }

    func testDumbbellOnlyEquipmentConstraint() throws {
        let profile = UserProfile()
        profile.age = 28
        profile.experienceLevel = .beginner
        profile.fitnessLevel = .beginner
        profile.trainingDaysPerWeek = 3
        profile.availableEquipment = [.dumbbell]

        let program = WorkoutProgramGenerator.generateProgram(
            request: ProgramGenerationRequest(profile: profile),
            catalog: catalog
        )

        for day in program.days {
            for ex in day.exercises {
                XCTAssertEqual(ex.equipment, .dumbbell)
            }
        }
    }
}
