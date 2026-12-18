import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class ActiveWorkoutManager {
    var isPresentingWorkoutScreen: Bool = false
    var hasActiveSession: Bool = false
    var programId: UUID?
    var programName: String = ""
    var dayName: String = ""
    var startedAt: Date = Date()
    var isPaused: Bool = false
    var pausedAt: Date?
    var accumulatedPausedSeconds: Int = 0
    var currentExerciseIndex: Int = 0
    var exercises: [PerformedExercise] = []
    var notes: String = ""
    var elapsedSeconds: Int = 0
    var lastFinishSummary: WorkoutSessionRecord?

    let restTimer = RestTimerManager()

    private var elapsedTicker: Timer?
    private weak var modelContext: ModelContext?

    func attachContext(_ context: ModelContext) {
        self.modelContext = context
        restoreDraftIfPresent()
    }

    func restoreDraftIfPresent() {
        guard let context = modelContext else { return }
        let drafts = (try? context.fetch(FetchDescriptor<ActiveWorkoutDraft>())) ?? []
        guard let draft = drafts.sorted(by: { $0.updatedAt > $1.updatedAt }).first else {
            hasActiveSession = false
            return
        }

        programId = draft.programId
        programName = draft.programName
        dayName = draft.dayName
        startedAt = draft.startedAt
        isPaused = draft.isPaused
        pausedAt = draft.pausedAt
        accumulatedPausedSeconds = draft.accumulatedPausedSeconds
        currentExerciseIndex = draft.currentExerciseIndex
        exercises = draft.exercises
        notes = draft.notes
        hasActiveSession = !exercises.isEmpty
        updateElapsed()
        startElapsedTicker()
    }

    func startWorkout(
        program: WorkoutProgramRecord?,
        day: PlannedWorkoutDay,
        exerciseCatalog: [ExerciseRecord],
        history: [WorkoutSessionRecord],
        settings: UserSettingsRecord?
    ) {
        guard let context = modelContext else { return }
        clearAllDrafts(in: context)

        let exByKey = Dictionary(uniqueKeysWithValues: exerciseCatalog.map { ($0.key, $0) })
        let sortedHistory = history.sorted { $0.finishedAt > $1.finishedAt }

        let builtExercises: [PerformedExercise] = day.exercises.map { planned in
            let catalogEx = exByKey[planned.exerciseKey]
            let prevSets = previousSets(for: planned.exerciseKey, in: sortedHistory)
            var sets: [PerformedSet] = []

            for wIdx in 0..<planned.warmupSets {
                let baseWeight = planned.recommendedWeightKg ?? prevSets.first?.weightKg ?? 20.0
                let warmupKg = max(0, ((baseWeight * (wIdx == 0 ? 0.5 : 0.72)) / 2.5).rounded() * 2.5)
                sets.append(
                    PerformedSet(
                        setNumber: wIdx + 1,
                        setType: .warmup,
                        weightKg: warmupKg,
                        reps: 8,
                        previousSummary: nil,
                        isCompleted: false
                    )
                )
            }

            for sIdx in 0..<max(1, planned.workingSets) {
                let prev = sIdx < prevSets.count ? prevSets[sIdx] : prevSets.last
                let weight = prev?.weightKg ?? planned.recommendedWeightKg ?? 0
                let reps = prev?.reps ?? planned.repMin
                let prevText = prev.map { "\(ProgressionAnalyzer.formatWeight($0.weightKg)) кг × \($0.reps)" }
                let setType: SetType = (planned.hasDropSet && sIdx == planned.workingSets - 1) ? .dropSet : .working

                sets.append(
                    PerformedSet(
                        setNumber: sIdx + 1,
                        setType: setType,
                        weightKg: weight,
                        reps: reps,
                        rir: planned.targetRIR,
                        previousSummary: prevText,
                        isCompleted: false
                    )
                )
            }

            return PerformedExercise(
                exerciseKey: planned.exerciseKey,
                exerciseName: planned.exerciseName,
                primaryMuscle: catalogEx?.primaryMuscle ?? planned.primaryMuscle,
                secondaryMuscles: catalogEx?.secondaryMuscles ?? [],
                equipment: catalogEx?.equipment ?? planned.equipment,
                targetRepMin: planned.repMin,
                targetRepMax: planned.repMax,
                restSeconds: planned.restSeconds,
                targetRIR: planned.targetRIR,
                supersetGroup: planned.supersetGroup,
                notes: planned.notes,
                isSkipped: false,
                sets: sets
            )
        }

        programId = program?.id
        programName = program?.name ?? "Свободная тренировка"
        dayName = day.name
        startedAt = Date()
        isPaused = false
        pausedAt = nil
        accumulatedPausedSeconds = 0
        currentExerciseIndex = 0
        exercises = builtExercises
        notes = ""
        hasActiveSession = true
        isPresentingWorkoutScreen = true
        restTimer.notificationsEnabled = settings?.enableRestTimerNotifications ?? true

        persistDraftImmediately()
        startElapsedTicker()
        if let first = exercises.first {
            let nextName = exercises.count > 1 ? exercises[1].exerciseName : nil
            LiveActivityManager.shared.startWorkoutActivity(
                workoutTitle: dayName,
                exerciseName: first.exerciseName,
                setIndex: 1,
                totalSets: first.sets.count,
                workoutStartDate: startedAt,
                totalExercises: exercises.count,
                nextExerciseName: nextName
            )
        }
    }

    func startQuickEmptyWorkout(settings: UserSettingsRecord?) {
        let emptyDay = PlannedWorkoutDay(name: "Свободная тренировка", exercises: [])
        startWorkout(program: nil, day: emptyDay, exerciseCatalog: [], history: [], settings: settings)
    }

    func handleAppBecameActive() {
        guard hasActiveSession else { return }
        updateElapsed()
        restTimer.tick()
        syncLiveActivity()
    }

    func toggleSetCompletion(exerciseIndex: Int, setIndex: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }

        exercises[exerciseIndex].sets[setIndex].isCompleted.toggle()
        let completed = exercises[exerciseIndex].sets[setIndex].isCompleted
        currentExerciseIndex = exerciseIndex

        if completed {
            let ex = exercises[exerciseIndex]
            let workingSets = ex.sets.filter { $0.setType != .warmup }
            let allWorkingDone = !workingSets.isEmpty && workingSets.allSatisfy(\.isCompleted)

            // Detect instant personal record if this set beats existing stored PRs
            var hitPRNow = false
            let currentSet = ex.sets[setIndex]
            if currentSet.setType != .warmup, currentSet.weightKg > 0, currentSet.reps > 0, let context = modelContext {
                let targetKey = ex.exerciseKey
                let descriptor = FetchDescriptor<PersonalRecordEntity>(
                    predicate: #Predicate<PersonalRecordEntity> { pr in
                        pr.exerciseKey == targetKey
                    }
                )
                let existingPRs = (try? context.fetch(descriptor)) ?? []
                let prevBestWeight = existingPRs.filter { $0.recordType == .maxWeight }.map(\.value).max() ?? 0
                if prevBestWeight > 0 && currentSet.weightKg > prevBestWeight {
                    hitPRNow = true
                }
            }

            if hitPRNow {
                HapticManager.shared.personalRecord()
            } else if allWorkingDone {
                HapticManager.shared.exerciseCompleted()
            } else {
                HapticManager.shared.setCompleted()
            }
            restTimer.start(seconds: exercises[exerciseIndex].restSeconds)
        } else {
            HapticManager.shared.selection()
        }

        persistDraftImmediately()
        syncLiveActivity()
    }

    func updateSet(exerciseIndex: Int, setIndex: Int, weightKg: Double? = nil, reps: Int? = nil, rir: Int? = nil, setType: SetType? = nil) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        if let weightKg { exercises[exerciseIndex].sets[setIndex].weightKg = max(0, weightKg) }
        if let reps { exercises[exerciseIndex].sets[setIndex].reps = max(0, reps) }
        if let rir { exercises[exerciseIndex].sets[setIndex].rir = min(10, max(0, rir)) }
        if let setType { exercises[exerciseIndex].sets[setIndex].setType = setType }
        persistDraftImmediately()
    }

    func applyRecommendedWeight(_ weightKg: Double, toExerciseAt index: Int) {
        guard exercises.indices.contains(index) else { return }
        for idx in exercises[index].sets.indices where exercises[index].sets[idx].setType != .warmup && !exercises[index].sets[idx].isCompleted {
            exercises[index].sets[idx].weightKg = weightKg
            exercises[index].sets[idx].reps = exercises[index].targetRepMin
        }
        persistDraftImmediately()
    }

    func addSet(toExerciseAt index: Int, setType: SetType = .working) {
        guard exercises.indices.contains(index) else { return }
        let lastSet = exercises[index].sets.last
        let nextNum = exercises[index].sets.filter { $0.setType == setType }.count + 1
        let newSet = PerformedSet(
            setNumber: nextNum,
            setType: setType,
            weightKg: lastSet?.weightKg ?? 0,
            reps: lastSet?.reps ?? exercises[index].targetRepMin,
            rir: exercises[index].targetRIR,
            previousSummary: nil,
            isCompleted: false
        )
        exercises[index].sets.append(newSet)
        persistDraftImmediately()
    }

    func removeSet(exerciseIndex: Int, setIndex: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex),
              exercises[exerciseIndex].sets.count > 1 else { return }
        exercises[exerciseIndex].sets.remove(at: setIndex)
        persistDraftImmediately()
    }

    func addExercise(_ exercise: ExerciseRecord, history: [WorkoutSessionRecord]) {
        let prev = previousSets(for: exercise.key, in: history.sorted { $0.finishedAt > $1.finishedAt })
        var sets: [PerformedSet] = []
        for idx in 0..<3 {
            let p = idx < prev.count ? prev[idx] : prev.last
            sets.append(
                PerformedSet(
                    setNumber: idx + 1,
                    setType: .working,
                    weightKg: p?.weightKg ?? 0,
                    reps: p?.reps ?? 10,
                    rir: 2,
                    previousSummary: p.map { "\(ProgressionAnalyzer.formatWeight($0.weightKg)) кг × \($0.reps)" },
                    isCompleted: false
                )
            )
        }
        exercises.append(
            PerformedExercise(
                exerciseKey: exercise.key,
                exerciseName: exercise.name,
                primaryMuscle: exercise.primaryMuscle,
                secondaryMuscles: exercise.secondaryMuscles,
                equipment: exercise.equipment,
                targetRepMin: 8,
                targetRepMax: 12,
                restSeconds: 90,
                targetRIR: 2,
                sets: sets
            )
        )
        persistDraftImmediately()
    }

    func replaceExercise(at index: Int, with replacement: ExerciseRecord, resetWeights: Bool, history: [WorkoutSessionRecord]) {
        guard exercises.indices.contains(index) else { return }
        let old = exercises[index]
        let prev = previousSets(for: replacement.key, in: history.sorted { $0.finishedAt > $1.finishedAt })

        let newSets: [PerformedSet] = old.sets.enumerated().map { idx, oldSet in
            let p = idx < prev.count ? prev[idx] : prev.last
            let newWeight: Double
            if let p {
                newWeight = p.weightKg
            } else if resetWeights {
                newWeight = 0
            } else {
                newWeight = oldSet.weightKg
            }
            return PerformedSet(
                setNumber: oldSet.setNumber,
                setType: oldSet.setType,
                weightKg: newWeight,
                reps: p?.reps ?? oldSet.reps,
                rir: oldSet.rir,
                previousSummary: p.map { "\(ProgressionAnalyzer.formatWeight($0.weightKg)) кг × \($0.reps)" },
                isCompleted: false
            )
        }

        exercises[index] = PerformedExercise(
            exerciseKey: replacement.key,
            exerciseName: replacement.name,
            primaryMuscle: replacement.primaryMuscle,
            secondaryMuscles: replacement.secondaryMuscles,
            equipment: replacement.equipment,
            targetRepMin: old.targetRepMin,
            targetRepMax: old.targetRepMax,
            restSeconds: old.restSeconds,
            targetRIR: old.targetRIR,
            supersetGroup: old.supersetGroup,
            notes: "",
            isSkipped: false,
            sets: newSets
        )
        persistDraftImmediately()
    }

    func toggleSkipExercise(at index: Int) {
        guard exercises.indices.contains(index) else { return }
        exercises[index].isSkipped.toggle()
        persistDraftImmediately()
    }

    func moveExercises(from source: IndexSet, to destination: Int) {
        var moved = exercises
        moved.move(fromOffsets: source, toOffset: destination)
        exercises = moved
        persistDraftImmediately()
    }

    func updateExerciseNotes(at index: Int, notes: String) {
        guard exercises.indices.contains(index) else { return }
        exercises[index].notes = notes
        persistDraftImmediately()
    }

    func togglePause() {
        if isPaused {
            if let pausedAt {
                accumulatedPausedSeconds += max(0, Int(Date().timeIntervalSince(pausedAt)))
            }
            self.pausedAt = nil
            isPaused = false
        } else {
            pausedAt = Date()
            isPaused = true
        }
        updateElapsed()
        persistDraftImmediately()
    }

    func finishWorkout(subjectiveRPE: Double, sessionNotes: String, context: ModelContext) throws -> WorkoutSessionRecord {
        updateElapsed()
        let endDate = Date()

        // Evaluate Personal Records against existing records
        let existingPRs = (try? context.fetch(FetchDescriptor<PersonalRecordEntity>())) ?? []
        var maxWeightByKey: [String: Double] = [:]
        var maxE1RMByKey: [String: Double] = [:]
        for pr in existingPRs {
            if pr.recordType == .maxWeight {
                maxWeightByKey[pr.exerciseKey] = max(maxWeightByKey[pr.exerciseKey] ?? 0, pr.value)
            } else if pr.recordType == .estimated1RM {
                maxE1RMByKey[pr.exerciseKey] = max(maxE1RMByKey[pr.exerciseKey] ?? 0, pr.value)
            }
        }

        var prCount = 0
        var finalExercises = exercises
        let sessionId = UUID()

        for exIdx in finalExercises.indices where !finalExercises[exIdx].isSkipped {
            let exKey = finalExercises[exIdx].exerciseKey
            let exName = finalExercises[exIdx].exerciseName
            var sessionBestWeight = maxWeightByKey[exKey] ?? 0
            var sessionBestE1RM = maxE1RMByKey[exKey] ?? 0

            for setIdx in finalExercises[exIdx].sets.indices {
                let s = finalExercises[exIdx].sets[setIdx]
                guard s.isCompleted, s.setType != .warmup, s.weightKg > 0, s.reps > 0 else { continue }

                var hitPR = false
                if s.weightKg > sessionBestWeight {
                    sessionBestWeight = s.weightKg
                    hitPR = true
                    let pr = PersonalRecordEntity()
                    pr.exerciseKey = exKey
                    pr.exerciseName = exName
                    pr.recordType = .maxWeight
                    pr.value = s.weightKg
                    pr.weightKg = s.weightKg
                    pr.reps = s.reps
                    pr.achievedAt = endDate
                    pr.sessionId = sessionId
                    context.insert(pr)
                    prCount += 1
                }

                let e1rm = StrengthMetricsCalculator.estimated1RM(weightKg: s.weightKg, reps: s.reps).averageKg
                if e1rm > sessionBestE1RM {
                    sessionBestE1RM = e1rm
                    if !hitPR {
                        hitPR = true
                        prCount += 1
                    }
                    let pr = PersonalRecordEntity()
                    pr.exerciseKey = exKey
                    pr.exerciseName = exName
                    pr.recordType = .estimated1RM
                    pr.value = e1rm
                    pr.weightKg = s.weightKg
                    pr.reps = s.reps
                    pr.achievedAt = endDate
                    pr.sessionId = sessionId
                    context.insert(pr)
                }

                finalExercises[exIdx].sets[setIdx].isPersonalRecord = hitPR
            }
        }

        let tonnage = StrengthMetricsCalculator.sessionTonnage(exercises: finalExercises)
        let session = WorkoutSessionRecord()
        session.id = sessionId
        session.programId = programId
        session.programNameSnapshot = programName
        session.dayName = dayName
        session.startedAt = startedAt
        session.finishedAt = endDate
        session.durationSeconds = max(60, elapsedSeconds)
        session.totalVolumeKg = tonnage
        session.subjectiveDifficultyRPE = subjectiveRPE
        session.notes = sessionNotes.isEmpty ? notes : sessionNotes
        session.exercises = finalExercises
        session.personalRecordsCount = prCount

        context.insert(session)
        clearAllDrafts(in: context)
        try context.save()

        restTimer.stop()
        elapsedTicker?.invalidate()
        elapsedTicker = nil
        hasActiveSession = false
        isPresentingWorkoutScreen = false
        lastFinishSummary = session
        LiveActivityManager.shared.endWorkoutActivity()
        HapticManager.shared.workoutCompleted()

        // Optional Apple Health export if enabled
        let settings = (try? context.fetch(FetchDescriptor<UserSettingsRecord>()))?.first
        if settings?.healthKitEnabled == true {
            let minutes = Double(session.durationSeconds) / 60.0
            let approxKcal = minutes * 5.2
            Task {
                _ = await HealthServiceProvider.makeService().saveWorkout(
                    title: session.dayName,
                    startDate: session.startedAt,
                    endDate: session.finishedAt,
                    estimatedKcal: approxKcal
                )
            }
        }

        return session
    }

    func discardActiveWorkout() {
        if let context = modelContext {
            clearAllDrafts(in: context)
            try? context.save()
        }
        restTimer.stop()
        elapsedTicker?.invalidate()
        elapsedTicker = nil
        hasActiveSession = false
        isPresentingWorkoutScreen = false
        exercises = []
        LiveActivityManager.shared.endWorkoutActivity()
    }

    func persistDraftImmediately() {
        guard let context = modelContext, hasActiveSession else { return }
        let drafts = (try? context.fetch(FetchDescriptor<ActiveWorkoutDraft>())) ?? []
        let draft = drafts.first ?? ActiveWorkoutDraft()
        if drafts.isEmpty {
            context.insert(draft)
        }
        draft.programId = programId
        draft.programName = programName
        draft.dayName = dayName
        draft.startedAt = startedAt
        draft.pausedAt = pausedAt
        draft.accumulatedPausedSeconds = accumulatedPausedSeconds
        draft.currentExerciseIndex = currentExerciseIndex
        draft.exercises = exercises
        draft.notes = notes
        draft.isPaused = isPaused
        draft.updatedAt = Date()
        try? context.save()
    }

    private func clearAllDrafts(in context: ModelContext) {
        let drafts = (try? context.fetch(FetchDescriptor<ActiveWorkoutDraft>())) ?? []
        for d in drafts {
            context.delete(d)
        }
    }

    private func previousSets(for exerciseKey: String, in sortedHistory: [WorkoutSessionRecord]) -> [PerformedSet] {
        for session in sortedHistory {
            if let ex = session.exercises.first(where: { $0.exerciseKey == exerciseKey && !$0.isSkipped }) {
                let working = ex.sets.filter { $0.setType != .warmup && $0.isCompleted }
                if !working.isEmpty { return working }
            }
        }
        return []
    }

    private func startElapsedTicker() {
        elapsedTicker?.invalidate()
        elapsedTicker = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateElapsed()
            }
        }
    }

    private func updateElapsed() {
        guard hasActiveSession else { return }
        if isPaused, let pausedAt {
            elapsedSeconds = max(0, Int(pausedAt.timeIntervalSince(startedAt)) - accumulatedPausedSeconds)
        } else {
            elapsedSeconds = max(0, Int(Date().timeIntervalSince(startedAt)) - accumulatedPausedSeconds)
        }
    }

    private func syncLiveActivity() {
        let idx = min(currentExerciseIndex, max(0, exercises.count - 1))
        guard exercises.indices.contains(idx) else { return }
        let current = exercises[idx]
        let completedSets = current.sets.filter(\.isCompleted).count
        let completedEx = exercises.filter { ex in
            ex.isSkipped || (!ex.sets.isEmpty && ex.sets.allSatisfy(\.isCompleted))
        }.count

        let nextExercise = exercises.indices.contains(idx + 1) ? exercises[idx + 1].exerciseName : nil

        LiveActivityManager.shared.updateWorkoutActivity(
            exerciseName: current.exerciseName,
            setIndex: min(current.sets.count, completedSets + 1),
            totalSets: current.sets.count,
            restEndDate: restTimer.isRunning ? restTimer.endDate : nil,
            workoutStartDate: startedAt,
            completedExercises: completedEx,
            totalExercises: exercises.count,
            nextExerciseName: nextExercise
        )
    }

    var completedExercisesCount: Int {
        exercises.filter { ex in
            !ex.isSkipped && !ex.sets.isEmpty && ex.sets.filter { $0.setType != .warmup }.allSatisfy(\.isCompleted)
        }.count
    }

    var overallProgressFraction: Double {
        let totalSets = exercises.filter { !$0.isSkipped }.flatMap(\.sets).count
        guard totalSets > 0 else { return 0 }
        let doneSets = exercises.filter { !$0.isSkipped }.flatMap(\.sets).filter(\.isCompleted).count
        return Double(doneSets) / Double(totalSets)
    }

    var formattedElapsed: String {
        let hrs = elapsedSeconds / 3600
        let mins = (elapsedSeconds % 3600) / 60
        let secs = elapsedSeconds % 60
        if hrs > 0 {
            return String(format: "%d:%02d:%02d", hrs, mins, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }
}
