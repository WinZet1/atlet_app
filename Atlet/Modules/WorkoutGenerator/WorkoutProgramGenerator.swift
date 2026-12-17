import Foundation

struct ProgramGenerationRequest {
    var profile: UserProfile
    var preferredSplit: SplitType?
    var daysPerWeekOverride: Int?
    var sessionDurationOverride: Int?
    var goalOverride: TrainingGoal?
    var periodizationOverride: PeriodizationType?
    var durationWeeks: Int = 8
}

enum WorkoutProgramGenerator {
    static func generateProgram(
        request: ProgramGenerationRequest,
        catalog: [ExerciseRecord]
    ) -> WorkoutProgramRecord {
        let profile = request.profile
        let isMinor = profile.isMinor
        let effectiveExperience = minExperience(profile.experienceLevel, profile.fitnessLevel)
        let goal = sanitizeGoal(request.goalOverride ?? profile.primaryGoal, isMinor: isMinor)

        var daysCount = min(6, max(2, request.daysPerWeekOverride ?? profile.trainingDaysPerWeek))
        if (isMinor || effectiveExperience == .beginner) && daysCount > 4 {
            // Protect beginners and adolescents from excessive systemic fatigue
            daysCount = 4
        }

        let durationMinutes = min(120, max(30, request.sessionDurationOverride ?? profile.sessionDurationMinutes))
        let split = chooseSplit(
            preferred: request.preferredSplit,
            daysPerWeek: daysCount,
            goal: goal,
            experience: effectiveExperience,
            isMinor: isMinor
        )

        let periodization = choosePeriodization(
            override: request.periodizationOverride,
            goal: goal,
            experience: effectiveExperience
        )

        let safeCatalog = filterSafeCatalog(
            catalog: catalog,
            equipment: Set(profile.availableEquipment),
            limitations: Set(profile.limitations),
            excludedIds: Set(profile.excludedExerciseIds),
            maxDifficulty: effectiveExperience
        )

        let preferredSet = Set(profile.preferredExerciseIds)
        let targetWeeklySets = weeklyVolumeTarget(
            experience: effectiveExperience,
            age: profile.age,
            recovery: profile.recoveryLevel,
            goal: goal
        )

        let dayBlueprints = buildDayBlueprints(split: split, daysPerWeek: daysCount)
        let maxExercisesPerDay = maxExercisesForDuration(durationMinutes)
        let baseRIR = targetRIR(goal: goal, experience: effectiveExperience, isMinor: isMinor)
        let repProfile = repAndRestProfile(goal: goal, isMinor: isMinor)

        var usedGlobalExercises: Set<String> = []
        var plannedDays: [PlannedWorkoutDay] = []

        for (dayIndex, blueprint) in dayBlueprints.enumerated() {
            var dayExercises: [PlannedExercise] = []
            var usedInDay: Set<String> = []
            let slots = Array(blueprint.slots.prefix(maxExercisesPerDay))

            for slot in slots {
                if let picked = pickExercise(
                    for: slot,
                    from: safeCatalog,
                    fallbackCatalog: catalog,
                    limitations: Set(profile.limitations),
                    excludedIds: Set(profile.excludedExerciseIds),
                    preferredIds: preferredSet,
                    usedInDay: usedInDay,
                    usedGlobally: usedGlobalExercises,
                    preferFreshVariant: dayIndex > 0
                ) {
                    usedInDay.insert(picked.key)
                    usedGlobalExercises.insert(picked.key)

                    let setsCount = calculateWorkingSets(
                        slot: slot,
                        weeklyTarget: targetWeeklySets,
                        splitFrequencyForMuscle: frequencyCount(for: slot.muscle, in: dayBlueprints),
                        durationMinutes: durationMinutes,
                        isCompound: picked.isCompound
                    )

                    let isPrimaryCompound = picked.isCompound && dayExercises.count < 2
                    let reps = isPrimaryCompound ? repProfile.compoundReps : repProfile.isolationReps
                    let rest = isPrimaryCompound ? repProfile.compoundRest : repProfile.isolationRest
                    let warmups = isPrimaryCompound ? (effectiveExperience == .beginner ? 1 : 2) : 0
                    let recommendedKg = estimateStartingWeight(
                        for: picked,
                        workingWeights: profile.currentWorkingWeights,
                        repMid: (reps.lowerBound + reps.upperBound) / 2
                    )

                    dayExercises.append(
                        PlannedExercise(
                            exerciseKey: picked.key,
                            exerciseName: picked.name,
                            primaryMuscle: picked.primaryMuscle,
                            equipment: picked.equipment,
                            warmupSets: warmups,
                            workingSets: setsCount,
                            repMin: reps.lowerBound,
                            repMax: reps.upperBound,
                            recommendedWeightKg: recommendedKg,
                            restSeconds: rest,
                            targetRIR: baseRIR,
                            supersetGroup: nil,
                            notes: picked.safetyNotes
                        )
                    )
                }
            }

            plannedDays.append(PlannedWorkoutDay(name: blueprint.title, exercises: dayExercises))
        }

        let estimatedMinutes = estimateAverageSessionMinutes(days: plannedDays)
        let rationale = buildRationale(
            profile: profile,
            effectiveExperience: effectiveExperience,
            goal: goal,
            split: split,
            daysCount: daysCount,
            periodization: periodization,
            weeklySets: targetWeeklySets,
            estimatedMinutes: estimatedMinutes
        )

        let record = WorkoutProgramRecord()
        record.key = "gen_\(UUID().uuidString)"
        record.name = "Персональный план: \(split.displayName) (\(daysCount) дн.)"
        record.programDescription = "Автоматически составленная программа на \(request.durationWeeks) нед. по \(daysCount) тренировок в неделю (~\(estimatedMinutes) мин/занятие)."
        record.rationale = rationale
        record.difficulty = effectiveExperience
        record.goal = goal
        record.splitType = split
        record.periodizationType = periodization
        record.durationWeeks = request.durationWeeks
        record.daysPerWeek = daysCount
        record.requiredEquipment = profile.availableEquipment
        record.progressionPrinciple = isMinor
            ? "Щадящая двойная прогрессия с сохранением 2–3 повторений в запасе и контролем техники."
            : "Двойная прогрессия: выход на верхнюю границу повторений во всех подходах с целевым RIR \(baseRIR), затем шаг увеличения веса."
        record.adultOnly = false
        record.sourceType = .generated
        record.isActive = true
        record.currentCycleWeek = 1
        record.cycleStartDate = Date()
        record.days = plannedDays

        return record
    }

    // MARK: - Internal Helpers

    private struct ExerciseSlot {
        let muscle: MuscleGroup
        let preferredPattern: MovementPattern?
        let preferCompound: Bool
    }

    private struct DayBlueprint {
        let title: String
        let slots: [ExerciseSlot]
    }

    private static func minExperience(_ a: ExperienceLevel, _ b: ExperienceLevel) -> ExperienceLevel {
        a.rank <= b.rank ? a : b
    }

    private static func sanitizeGoal(_ goal: TrainingGoal, isMinor: Bool) -> TrainingGoal {
        if isMinor && goal == .bodyRecomposition {
            return .generalFitness
        }
        return goal
    }

    private static func chooseSplit(
        preferred: SplitType?,
        daysPerWeek: Int,
        goal: TrainingGoal,
        experience: ExperienceLevel,
        isMinor: Bool
    ) -> SplitType {
        if let preferred, preferred != .custom {
            if preferred == .pushPullLegs && daysPerWeek < 3 {
                return .fullBody
            }
            if preferred == .broSplit && (daysPerWeek < 3 || experience == .beginner) {
                return .fullBody
            }
            return preferred
        }

        if goal == .strength {
            return daysPerWeek <= 3 ? .fullBody : .upperLower
        }
        if experience == .beginner || isMinor || daysPerWeek <= 2 {
            return daysPerWeek == 4 && experience != .beginner ? .upperLower : .fullBody
        }
        switch daysPerWeek {
        case 2: return .fullBody
        case 3: return experience == .advanced ? .pushPullLegs : .fullBody
        case 4: return .upperLower
        case 5: return .combined
        default: return .pushPullLegs
        }
    }

    private static func choosePeriodization(
        override: PeriodizationType?,
        goal: TrainingGoal,
        experience: ExperienceLevel
    ) -> PeriodizationType {
        if let override { return override }
        switch goal {
        case .strength: return experience == .advanced ? .block : .linear
        case .hypertrophy: return experience == .beginner ? .linear : .undulating
        case .powerbuilding: return .block
        default: return .linear
        }
    }

    private static func filterSafeCatalog(
        catalog: [ExerciseRecord],
        equipment: Set<Equipment>,
        limitations: Set<InjuryLimitation>,
        excludedIds: Set<String>,
        maxDifficulty: ExperienceLevel
    ) -> [ExerciseRecord] {
        catalog.filter { ex in
            guard !excludedIds.contains(ex.key) else { return false }
            guard limitations.isDisjoint(with: Set(ex.jointStressTags)) else { return false }
            if !equipment.isEmpty && !equipment.contains(ex.equipment) {
                return false
            }
            if maxDifficulty == .beginner && ex.difficulty == .advanced {
                return false
            }
            return true
        }
    }

    private static func weeklyVolumeTarget(
        experience: ExperienceLevel,
        age: Int,
        recovery: RecoveryLevel,
        goal: TrainingGoal
    ) -> Int {
        var base: Int
        switch experience {
        case .beginner: base = 9
        case .intermediate: base = 12
        case .advanced: base = 15
        }

        if age < 18 {
            base = min(base, 10)
        } else if age >= 50 {
            base = max(7, base - 2)
        }

        switch recovery {
        case .low: base = max(6, base - 2)
        case .normal: break
        case .high: base = min(16, base + 1)
        }

        if goal == .returnAfterBreak || goal == .maintenance {
            base = max(6, base - 3)
        }
        return base
    }

    private static func maxExercisesForDuration(_ minutes: Int) -> Int {
        switch minutes {
        case ..<40: return 4
        case 40..<55: return 5
        case 55..<75: return 6
        default: return 7
        }
    }

    private static func targetRIR(goal: TrainingGoal, experience: ExperienceLevel, isMinor: Bool) -> Int {
        if isMinor || experience == .beginner || goal == .returnAfterBreak {
            return 3
        }
        return goal == .strength ? 2 : 2
    }

    private static func repAndRestProfile(
        goal: TrainingGoal,
        isMinor: Bool
    ) -> (compoundReps: ClosedRange<Int>, isolationReps: ClosedRange<Int>, compoundRest: Int, isolationRest: Int) {
        if isMinor {
            return (8...12, 10...15, 120, 60)
        }
        switch goal {
        case .strength:
            return (4...6, 8...10, 180, 90)
        case .endurance:
            return (12...15, 15...20, 60, 45)
        case .powerbuilding:
            return (5...8, 10...14, 150, 75)
        case .hypertrophy, .bodyRecomposition:
            return (6...10, 10...15, 120, 60)
        default:
            return (8...12, 10...14, 105, 60)
        }
    }

    private static func buildDayBlueprints(split: SplitType, daysPerWeek: Int) -> [DayBlueprint] {
        switch split {
        case .fullBody, .strengthFocus, .hypertrophyFocus, .custom:
            return (0..<daysPerWeek).map { idx in
                if idx % 2 == 0 {
                    return DayBlueprint(
                        title: "День \(idx + 1) — Всё тело (акцент А)",
                        slots: [
                            ExerciseSlot(muscle: .quads, preferredPattern: .quadDominant, preferCompound: true),
                            ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: true),
                            ExerciseSlot(muscle: .lats, preferredPattern: .verticalPull, preferCompound: true),
                            ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: true),
                            ExerciseSlot(muscle: .sideDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                            ExerciseSlot(muscle: .abs, preferredPattern: .coreFlexion, preferCompound: false),
                            ExerciseSlot(muscle: .biceps, preferredPattern: .armFlexion, preferCompound: false),
                        ]
                    )
                } else {
                    return DayBlueprint(
                        title: "День \(idx + 1) — Всё тело (акцент Б)",
                        slots: [
                            ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: true),
                            ExerciseSlot(muscle: .frontDelts, preferredPattern: .verticalPush, preferCompound: true),
                            ExerciseSlot(muscle: .upperBack, preferredPattern: .horizontalPull, preferCompound: true),
                            ExerciseSlot(muscle: .glutes, preferredPattern: .gluteIsolation, preferCompound: true),
                            ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: false),
                            ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
                            ExerciseSlot(muscle: .calves, preferredPattern: .calfRaise, preferCompound: false),
                        ]
                    )
                }
            }

        case .upperLower:
            let upperA = DayBlueprint(title: "Верх А (Базовый акцент)", slots: [
                ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: true),
                ExerciseSlot(muscle: .upperBack, preferredPattern: .horizontalPull, preferCompound: true),
                ExerciseSlot(muscle: .frontDelts, preferredPattern: .verticalPush, preferCompound: true),
                ExerciseSlot(muscle: .lats, preferredPattern: .verticalPull, preferCompound: true),
                ExerciseSlot(muscle: .biceps, preferredPattern: .armFlexion, preferCompound: false),
                ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
                ExerciseSlot(muscle: .rearDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
            ])
            let lowerA = DayBlueprint(title: "Низ А (Квадрицепс и кор)", slots: [
                ExerciseSlot(muscle: .quads, preferredPattern: .quadDominant, preferCompound: true),
                ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: true),
                ExerciseSlot(muscle: .glutes, preferredPattern: .gluteIsolation, preferCompound: true),
                ExerciseSlot(muscle: .quads, preferredPattern: .quadDominant, preferCompound: false),
                ExerciseSlot(muscle: .calves, preferredPattern: .calfRaise, preferCompound: false),
                ExerciseSlot(muscle: .abs, preferredPattern: .coreFlexion, preferCompound: false),
            ])
            let upperB = DayBlueprint(title: "Верх Б (Объём и баланс)", slots: [
                ExerciseSlot(muscle: .lats, preferredPattern: .verticalPull, preferCompound: true),
                ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: true),
                ExerciseSlot(muscle: .upperBack, preferredPattern: .horizontalPull, preferCompound: true),
                ExerciseSlot(muscle: .sideDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .rearDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
                ExerciseSlot(muscle: .biceps, preferredPattern: .armFlexion, preferCompound: false),
            ])
            let lowerB = DayBlueprint(title: "Низ Б (Задняя цепь и ягодицы)", slots: [
                ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: true),
                ExerciseSlot(muscle: .glutes, preferredPattern: .gluteIsolation, preferCompound: true),
                ExerciseSlot(muscle: .quads, preferredPattern: .quadDominant, preferCompound: true),
                ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: false),
                ExerciseSlot(muscle: .calves, preferredPattern: .calfRaise, preferCompound: false),
                ExerciseSlot(muscle: .core, preferredPattern: .coreStability, preferCompound: false),
            ])
            let cycle = [upperA, lowerA, upperB, lowerB]
            return (0..<daysPerWeek).map { cycle[$0 % cycle.count] }

        case .pushPullLegs, .combined:
            let push = DayBlueprint(title: "Push — Грудь, дельты, трицепс", slots: [
                ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: true),
                ExerciseSlot(muscle: .frontDelts, preferredPattern: .verticalPush, preferCompound: true),
                ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: false),
                ExerciseSlot(muscle: .sideDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
                ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
            ])
            let pull = DayBlueprint(title: "Pull — Спина, задние дельты, бицепс", slots: [
                ExerciseSlot(muscle: .lats, preferredPattern: .verticalPull, preferCompound: true),
                ExerciseSlot(muscle: .upperBack, preferredPattern: .horizontalPull, preferCompound: true),
                ExerciseSlot(muscle: .lats, preferredPattern: .horizontalPull, preferCompound: true),
                ExerciseSlot(muscle: .rearDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .biceps, preferredPattern: .armFlexion, preferCompound: false),
                ExerciseSlot(muscle: .forearms, preferredPattern: .armFlexion, preferCompound: false),
            ])
            let legs = DayBlueprint(title: "Legs — Ноги, ягодицы, пресс", slots: [
                ExerciseSlot(muscle: .quads, preferredPattern: .quadDominant, preferCompound: true),
                ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: true),
                ExerciseSlot(muscle: .glutes, preferredPattern: .gluteIsolation, preferCompound: true),
                ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: false),
                ExerciseSlot(muscle: .calves, preferredPattern: .calfRaise, preferCompound: false),
                ExerciseSlot(muscle: .abs, preferredPattern: .coreFlexion, preferCompound: false),
            ])
            let upperExtra = DayBlueprint(title: "Верх — Объёмный микс", slots: [
                ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: true),
                ExerciseSlot(muscle: .lats, preferredPattern: .verticalPull, preferCompound: true),
                ExerciseSlot(muscle: .sideDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .rearDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .biceps, preferredPattern: .armFlexion, preferCompound: false),
                ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
            ])
            let lowerExtra = DayBlueprint(title: "Низ — Задняя цепь и баланс", slots: [
                ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: true),
                ExerciseSlot(muscle: .quads, preferredPattern: .quadDominant, preferCompound: true),
                ExerciseSlot(muscle: .glutes, preferredPattern: .gluteIsolation, preferCompound: false),
                ExerciseSlot(muscle: .calves, preferredPattern: .calfRaise, preferCompound: false),
                ExerciseSlot(muscle: .core, preferredPattern: .coreStability, preferCompound: false),
            ])
            if split == .combined && daysPerWeek == 5 {
                return [push, pull, legs, upperExtra, lowerExtra]
            }
            let ppl = [push, pull, legs]
            return (0..<daysPerWeek).map { idx in
                var bp = ppl[idx % 3]
                if daysPerWeek > 3 {
                    bp = DayBlueprint(title: "\(bp.title) (\(idx / 3 + 1))", slots: bp.slots)
                }
                return bp
            }

        case .broSplit:
            let chestBiceps = DayBlueprint(title: "Грудь и бицепс", slots: [
                ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: true),
                ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: true),
                ExerciseSlot(muscle: .chest, preferredPattern: .horizontalPush, preferCompound: false),
                ExerciseSlot(muscle: .biceps, preferredPattern: .armFlexion, preferCompound: false),
                ExerciseSlot(muscle: .biceps, preferredPattern: .armFlexion, preferCompound: false),
            ])
            let backTriceps = DayBlueprint(title: "Спина и трицепс", slots: [
                ExerciseSlot(muscle: .lats, preferredPattern: .verticalPull, preferCompound: true),
                ExerciseSlot(muscle: .upperBack, preferredPattern: .horizontalPull, preferCompound: true),
                ExerciseSlot(muscle: .lats, preferredPattern: .horizontalPull, preferCompound: true),
                ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
                ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
            ])
            let legsShoulders = DayBlueprint(title: "Ноги, плечи и пресс", slots: [
                ExerciseSlot(muscle: .quads, preferredPattern: .quadDominant, preferCompound: true),
                ExerciseSlot(muscle: .hamstrings, preferredPattern: .hipHinge, preferCompound: true),
                ExerciseSlot(muscle: .frontDelts, preferredPattern: .verticalPush, preferCompound: true),
                ExerciseSlot(muscle: .sideDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .calves, preferredPattern: .calfRaise, preferCompound: false),
                ExerciseSlot(muscle: .abs, preferredPattern: .coreFlexion, preferCompound: false),
            ])
            let armsCore = DayBlueprint(title: "Дельты, руки и кор", slots: [
                ExerciseSlot(muscle: .sideDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .rearDelts, preferredPattern: .shoulderIsolation, preferCompound: false),
                ExerciseSlot(muscle: .biceps, preferredPattern: .armFlexion, preferCompound: false),
                ExerciseSlot(muscle: .triceps, preferredPattern: .armExtension, preferCompound: false),
                ExerciseSlot(muscle: .core, preferredPattern: .coreStability, preferCompound: false),
            ])
            let base = [chestBiceps, backTriceps, legsShoulders, armsCore]
            return (0..<daysPerWeek).map { base[$0 % base.count] }
        }
    }

    private static func pickExercise(
        for slot: ExerciseSlot,
        from safeCatalog: [ExerciseRecord],
        fallbackCatalog: [ExerciseRecord],
        limitations: Set<InjuryLimitation>,
        excludedIds: Set<String>,
        preferredIds: Set<String>,
        usedInDay: Set<String>,
        usedGlobally: Set<String>,
        preferFreshVariant: Bool
    ) -> ExerciseRecord? {
        let pool = safeCatalog.isEmpty
            ? fallbackCatalog.filter { !excludedIds.contains($0.key) && limitations.isDisjoint(with: Set($0.jointStressTags)) }
            : safeCatalog

        let candidates = pool.filter { $0.primaryMuscle == slot.muscle && !usedInDay.contains($0.key) }
        guard !candidates.isEmpty else { return nil }

        let ranked = candidates.sorted { a, b in
            let scoreA = scoreExercise(a, slot: slot, preferredIds: preferredIds, usedGlobally: usedGlobally, preferFreshVariant: preferFreshVariant)
            let scoreB = scoreExercise(b, slot: slot, preferredIds: preferredIds, usedGlobally: usedGlobally, preferFreshVariant: preferFreshVariant)
            if scoreA != scoreB { return scoreA > scoreB }
            return a.name < b.name
        }
        return ranked.first
    }

    private static func scoreExercise(
        _ ex: ExerciseRecord,
        slot: ExerciseSlot,
        preferredIds: Set<String>,
        usedGlobally: Set<String>,
        preferFreshVariant: Bool
    ) -> Int {
        var score = 0
        if preferredIds.contains(ex.key) { score += 40 }
        if ex.isCompound == slot.preferCompound { score += 25 }
        if let pattern = slot.preferredPattern, ex.movementPattern == pattern { score += 20 }
        if preferFreshVariant && !usedGlobally.contains(ex.key) { score += 15 }
        if ex.equipment == .barbell || ex.equipment == .dumbbell || ex.equipment == .cable { score += 5 }
        return score
    }

    private static func frequencyCount(for muscle: MuscleGroup, in blueprints: [DayBlueprint]) -> Int {
        let count = blueprints.filter { bp in bp.slots.contains { $0.muscle == muscle } }.count
        return max(1, count)
    }

    private static func calculateWorkingSets(
        slot: ExerciseSlot,
        weeklyTarget: Int,
        splitFrequencyForMuscle: Int,
        durationMinutes: Int,
        isCompound: Bool
    ) -> Int {
        let rawPerSession = Double(weeklyTarget) / Double(splitFrequencyForMuscle)
        var sets = Int(rawPerSession.rounded())
        if !slot.muscle.isLargeGroup && !isCompound {
            sets = min(sets, 3)
        }
        if durationMinutes < 45 {
            sets = min(sets, 3)
        }
        return min(4, max(2, sets))
    }

    private static func estimateStartingWeight(
        for exercise: ExerciseRecord,
        workingWeights: [String: Double],
        repMid: Int
    ) -> Double? {
        if let direct = workingWeights[exercise.key], direct > 0 {
            return direct
        }
        // Conservative interpolation from core lifts if provided
        if exercise.key.contains("incline_bench"), let bench = workingWeights["bench_press_barbell"], bench > 0 {
            return roundToStep(bench * 0.78, step: exercise.minWeightIncrementKg)
        }
        if exercise.key == "bench_press_dumbbell", let bench = workingWeights["bench_press_barbell"], bench > 0 {
            // Per dumbbell ~35% of barbell bench
            return roundToStep(bench * 0.35, step: max(2.0, exercise.minWeightIncrementKg))
        }
        if exercise.key == "romanian_deadlift_barbell", let dl = workingWeights["conventional_deadlift"], dl > 0 {
            return roundToStep(dl * 0.72, step: exercise.minWeightIncrementKg)
        }
        if exercise.key == "leg_press_45", let squat = workingWeights["back_squat_barbell"], squat > 0 {
            return roundToStep(squat * 1.35, step: 5.0)
        }
        if exercise.key == "lat_pulldown_wide", let row = workingWeights["barbell_bent_over_row"], row > 0 {
            return roundToStep(row * 0.8, step: 2.5)
        }
        let _ = repMid
        return nil
    }

    private static func roundToStep(_ value: Double, step: Double) -> Double {
        guard step > 0 else { return (value * 2).rounded() / 2 }
        return (value / step).rounded() * step
    }

    private static func estimateAverageSessionMinutes(days: [PlannedWorkoutDay]) -> Int {
        guard !days.isEmpty else { return 55 }
        let totalMinutes = days.reduce(0) { acc, day in
            let daySec = day.exercises.reduce(300) { exAcc, ex in
                let sets = ex.warmupSets + ex.workingSets
                return exAcc + sets * (45 + ex.restSeconds)
            }
            return acc + daySec / 60
        }
        return max(30, totalMinutes / days.count)
    }

    private static func buildRationale(
        profile: UserProfile,
        effectiveExperience: ExperienceLevel,
        goal: TrainingGoal,
        split: SplitType,
        daysCount: Int,
        periodization: PeriodizationType,
        weeklySets: Int,
        estimatedMinutes: Int
    ) -> String {
        var parts: [String] = []
        parts.append("Программа «\(split.displayName)» на \(daysCount) тренировочных дня(ей) в неделю подобрана под вашу цель «\(goal.displayName)» и уровень «\(effectiveExperience.displayName)».")
        parts.append("Целевой недельный объём — около \(weeklySets) рабочих подходов на крупную мышечную группу, что соответствует вашему возрасту (\(profile.age) лет) и текущему восстановлению.")
        parts.append("Используется \(periodization.displayName.lowercased()), а средняя продолжительность занятия составляет около \(estimatedMinutes) минут с учётом вашего лимита (\(profile.sessionDurationMinutes) мин).")
        if !profile.limitations.isEmpty {
            let names = profile.limitations.map(\.displayName).joined(separator: ", ")
            parts.append("Из программы автоматически исключены упражнения с повышенной нагрузкой на указанные зоны (\(names)).")
        }
        if profile.isMinor {
            parts.append("Включён безопасный подростковый режим: ограничены предельные веса, обязательный запас 2–3 RIR и приоритет техники.")
        }
        return parts.joined(separator: " ")
    }
}
