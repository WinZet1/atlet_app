import Foundation

struct Estimated1RMResult {
    let epleyKg: Double
    let brzyckiKg: Double?
    let averageKg: Double
    let reliabilityNote: String
}

enum StrengthMetricsCalculator {
    /// Calculates estimated 1RM using Epley and Brzycki formulas.
    /// Explicitly returns a reliability warning when reps > 10 because 1RM formulas lose accuracy at high reps.
    static func estimated1RM(weightKg: Double, reps: Int) -> Estimated1RMResult {
        guard weightKg > 0, reps >= 1 else {
            return Estimated1RMResult(epleyKg: 0, brzyckiKg: nil, averageKg: 0, reliabilityNote: "Недостаточно данных")
        }
        if reps == 1 {
            return Estimated1RMResult(
                epleyKg: weightKg,
                brzyckiKg: weightKg,
                averageKg: weightKg,
                reliabilityNote: "Расчёт выполнен по 1 повторению (фактический одноповторный результат)."
            )
        }

        let epley = weightKg * (1.0 + Double(reps) / 30.0)
        let brzycki: Double? = reps < 13 ? (weightKg * 36.0 / Double(37 - reps)) : nil
        let avg = brzycki.map { (epley + $0) / 2.0 } ?? epley

        let note: String
        if reps <= 6 {
            note = "Высокая точность оценки (диапазон 2–6 повт.). Это расчётный ориентир, а не фактический 1ПМ."
        } else if reps <= 10 {
            note = "Умеренная точность оценки (7–10 повт.). Не принимайте расчётный 1ПМ за фактически поднятый максимум."
        } else {
            note = "Пониженная точность: при >10 повторениях формулы Epley/Brzycki дают лишь примерный ориентир."
        }

        return Estimated1RMResult(
            epleyKg: (epley * 10).rounded() / 10,
            brzyckiKg: brzycki.map { ($0 * 10).rounded() / 10 },
            averageKg: (avg * 10).rounded() / 10,
            reliabilityNote: note
        )
    }

    static func sessionTonnage(exercises: [PerformedExercise]) -> Double {
        exercises
            .filter { !$0.isSkipped }
            .flatMap(\.sets)
            .filter { $0.isCompleted && $0.setType != .warmup }
            .reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
    }

    static func weeklySetsByMuscleGroup(
        sessions: [WorkoutSessionRecord],
        referenceDate: Date = Date()
    ) -> [MuscleGroup: Double] {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: referenceDate) ?? referenceDate
        let recent = sessions.filter { $0.finishedAt >= sevenDaysAgo && $0.finishedAt <= referenceDate }

        var result: [MuscleGroup: Double] = [:]
        for session in recent {
            for ex in session.exercises where !ex.isSkipped {
                let completedWorking = ex.sets.filter { $0.isCompleted && $0.setType != .warmup }.count
                guard completedWorking > 0 else { continue }
                result[ex.primaryMuscle, default: 0] += Double(completedWorking)
                for sec in ex.secondaryMuscles {
                    result[sec, default: 0] += Double(completedWorking) * 0.5
                }
            }
        }
        return result
    }

    static func programAdherencePercent(
        sessions: [WorkoutSessionRecord],
        plannedDaysPerWeek: Int,
        weeksWindow: Int = 4,
        referenceDate: Date = Date()
    ) -> Double {
        guard plannedDaysPerWeek > 0, weeksWindow > 0 else { return 0 }
        let start = Calendar.current.date(byAdding: .day, value: -(weeksWindow * 7), to: referenceDate) ?? referenceDate
        let count = sessions.filter { $0.finishedAt >= start && $0.finishedAt <= referenceDate }.count
        let target = Double(plannedDaysPerWeek * weeksWindow)
        return min(100.0, (Double(count) / target) * 100.0)
    }
}
