import SwiftData
import XCTest
@testable import Atlet

@MainActor
final class ActiveWorkoutAndTimerTests: XCTestCase {
    private var container: ModelContainer!

    override func setUp() async throws {
        container = try DataContainerFactory.makeContainer(inMemory: true)
        try SeedDataLoader.shared.seedIfNeeded(context: container.mainContext, bundle: .main)
    }

    func testDraftPersistenceAndCrashRecovery() throws {
        let manager = ActiveWorkoutManager()
        manager.attachContext(container.mainContext)

        let day = PlannedWorkoutDay(
            name: "Грудь и спина",
            exercises: [
                PlannedExercise(
                    exerciseKey: "bench_press_barbell",
                    exerciseName: "Жим штанги лёжа",
                    primaryMuscle: .chest,
                    equipment: .barbell,
                    warmupSets: 0,
                    workingSets: 2,
                    repMin: 6,
                    repMax: 8
                )
            ]
        )

        manager.startWorkout(program: nil, day: day, exerciseCatalog: [], history: [], settings: nil)
        manager.updateSet(exerciseIndex: 0, setIndex: 0, weightKg: 62.5, reps: 8)
        manager.toggleSetCompletion(exerciseIndex: 0, setIndex: 0)

        // Simulate fresh app launch re-attaching to the same store
        let recoveredManager = ActiveWorkoutManager()
        recoveredManager.attachContext(container.mainContext)

        XCTAssertTrue(recoveredManager.hasActiveSession)
        XCTAssertEqual(recoveredManager.dayName, "Грудь и спина")
        XCTAssertEqual(recoveredManager.exercises.first?.sets.first?.weightKg ?? 0, 62.5, accuracy: 0.01)
        XCTAssertEqual(recoveredManager.exercises.first?.sets.first?.isCompleted, true)
    }

    func testWorkoutHistoryImmutableWhenProgramChanges() throws {
        let program = WorkoutProgramRecord()
        program.key = "test_prog"
        program.name = "Исходная программа"
        let day = PlannedWorkoutDay(
            name: "День 1",
            exercises: [
                PlannedExercise(
                    exerciseKey: "goblet_squat_db",
                    exerciseName: "Гоблет-приседания",
                    primaryMuscle: .quads,
                    equipment: .dumbbell,
                    warmupSets: 0,
                    workingSets: 2,
                    repMin: 8,
                    repMax: 12
                )
            ]
        )
        program.days = [day]
        container.mainContext.insert(program)

        let manager = ActiveWorkoutManager()
        manager.attachContext(container.mainContext)
        manager.startWorkout(program: program, day: day, exerciseCatalog: [], history: [], settings: nil)
        manager.updateSet(exerciseIndex: 0, setIndex: 0, weightKg: 24, reps: 10)
        manager.toggleSetCompletion(exerciseIndex: 0, setIndex: 0)

        let savedSession = try manager.finishWorkout(subjectiveRPE: 8.0, sessionNotes: "Хорошо", context: container.mainContext)

        // Mutate or delete the program afterwards
        program.name = "Переименованная программа"
        program.days = []
        try container.mainContext.save()

        XCTAssertEqual(savedSession.programNameSnapshot, "Исходная программа")
        XCTAssertEqual(savedSession.exercises.first?.exerciseName, "Гоблет-приседания")
        XCTAssertEqual(savedSession.exercises.first?.sets.first?.weightKg ?? 0, 24, accuracy: 0.01)
    }

    func testRestTimerStartAdjustStop() {
        let timer = RestTimerManager()
        timer.notificationsEnabled = false
        timer.start(seconds: 60)

        XCTAssertTrue(timer.isRunning)
        XCTAssertGreaterThanOrEqual(timer.remainingSeconds, 59)

        timer.adjust(by: 15)
        XCTAssertGreaterThanOrEqual(timer.remainingSeconds, 73)

        timer.stop()
        XCTAssertFalse(timer.isRunning)
        XCTAssertEqual(timer.remainingSeconds, 0)
    }
}
