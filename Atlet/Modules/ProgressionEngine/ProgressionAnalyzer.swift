import Foundation

enum ProgressionRecommendationAction {
    case increaseWeight(newWeightKg: Double, stepKg: Double)
    case increaseReps(targetReps: Int)
    case maintain
    case deloadOrReduce(newWeightKg: Double)
    case checkRecovery
}

struct ProgressionRecommendation {
    let action: ProgressionRecommendationAction
    let title: String
    let explanation: String
    let requiresUserConfirmation: Bool
}

enum ProgressionAnalyzer {
    static func analyze(
        exerciseKey: String,
        targetRepMin: Int,
        targetRepMax: Int,
        targetWorkingSets: Int,
        minWeightStepKg: Double,
        recentSessions: [WorkoutSessionRecord],
        isMinor: Bool,
        progressionMode: ProgressionMode,
        customStepKg: Double = 2.5
    ) -> ProgressionRecommendation {
        let step = progressionMode == .customStep
            ? max(0.5, customStepKg)
            : (minWeightStepKg > 0 ? minWeightStepKg : 2.5)

        // Extract historical completed working sets for this exercise sorted newest -> oldest
        let matchingEntries: [(date: Date, sets: [PerformedSet])] = recentSessions
            .sorted { $0.finishedAt > $1.finishedAt }
            .compactMap { session in
                guard let ex = session.exercises.first(where: { $0.exerciseKey == exerciseKey && !$0.isSkipped }) else {
                    return nil
                }
                let working = ex.sets.filter { $0.setType != .warmup && $0.isCompleted }
                return working.isEmpty ? nil : (date: session.finishedAt, sets: working)
            }

        guard let latest = matchingEntries.first else {
            return ProgressionRecommendation(
                action: .maintain,
                title: "Первая фиксация упражнения",
                explanation: "Выполните запланированные подходы в комфортном весе с запасом 2–3 повторения.",
                requiresUserConfirmation: false
            )
        }

        // Check long training break (>14 days)
        let daysSinceLast = Calendar.current.dateComponents([.day], from: latest.date, to: Date()).day ?? 0
        if daysSinceLast > 14 {
            let lastWeight = latest.sets.map(\.weightKg).max() ?? 0
            let reduced = roundWeight(lastWeight * 0.9, step: step)
            return ProgressionRecommendation(
                action: .deloadOrReduce(newWeightKg: reduced),
                title: "Мягкий возврат после паузы (\(daysSinceLast) дн.)",
                explanation: "После перерыва более 2 недель рекомендуется временно снизить рабочий вес до \(formatWeight(reduced)) кг, чтобы безопасно адаптировать связки.",
                requiresUserConfirmation: true
            )
        }

        // Check multi-session regression across last 3 sessions
        if matchingEntries.count >= 3 {
            let volumes = matchingEntries.prefix(3).map { entry in
                entry.sets.reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
            }
            if volumes[0] < volumes[1] && volumes[1] < volumes[2] {
                return ProgressionRecommendation(
                    action: .checkRecovery,
                    title: "Снижение результатов 2+ тренировки подряд",
                    explanation: "Тоннаж в этом упражнении снижается. Проверьте сон, питание и уровень усталости — при необходимости проведите разгрузочную неделю.",
                    requiresUserConfirmation: false
                )
            }
        }

        let workingWeight = latest.sets.map(\.weightKg).max() ?? 0
        let allHitRepMax = latest.sets.count >= targetWorkingSets
            && latest.sets.allSatisfy { $0.reps >= targetRepMax }

        let avgRIR: Double? = {
            let rirs = latest.sets.compactMap(\.rir)
            guard !rirs.isEmpty else { return nil }
            return Double(rirs.reduce(0, +)) / Double(rirs.count)
        }()

        let minAllowedRIR: Double = isMinor ? 2.0 : 1.0
        let hasSufficientReserve = (avgRIR ?? (isMinor ? 2.0 : 1.5)) >= minAllowedRIR

        // Check if user is asking for linear weight increase vs double progression
        if progressionMode == .linearWeight && allHitRepMax && hasSufficientReserve && workingWeight > 0 {
            let nextWeight = roundWeight(workingWeight + step, step: step)
            return ProgressionRecommendation(
                action: .increaseWeight(newWeightKg: nextWeight, stepKg: step),
                title: "Предложение: повысить вес до \(formatWeight(nextWeight)) кг",
                explanation: "Целевые повторения выполнены уверенно. Подтвердите увеличение веса на \(formatWeight(step)) кг.",
                requiresUserConfirmation: true
            )
        }

        // Double progression (default and safest)
        if allHitRepMax && hasSufficientReserve {
            if minWeightStepKg <= 0 && workingWeight == 0 {
                return ProgressionRecommendation(
                    action: .increaseReps(targetReps: targetRepMax + 2),
                    title: "Прогрессия повторениями",
                    explanation: "Вы уверенно закрыли \(targetRepMax) повторений. Попробуйте добавить 1–2 повторения в подходах или усложнить темп.",
                    requiresUserConfirmation: false
                )
            }
            let nextWeight = roundWeight(workingWeight + step, step: step)
            return ProgressionRecommendation(
                action: .increaseWeight(newWeightKg: nextWeight, stepKg: step),
                title: "Готовность к повышению веса: \(formatWeight(nextWeight)) кг",
                explanation: "Все рабочие подходы закрыты на \(targetRepMax)+ повторений с достаточным запасом. Подтвердите шаг +\(formatWeight(step)) кг и начните с \(targetRepMin) повторений.",
                requiresUserConfirmation: true
            )
        }

        if allHitRepMax && !hasSufficientReserve {
            return ProgressionRecommendation(
                action: .maintain,
                title: "Сохранить текущий вес (\(formatWeight(workingWeight)) кг)",
                explanation: isMinor
                    ? "Повторения выполнены, но запас менее 2 RIR. Закрепите текущий вес с чистой техникой перед повышением."
                    : "Верхняя граница закрыта на пределе запаса. Повторите \(formatWeight(workingWeight)) кг для уверенного закрепления техники.",
                requiresUserConfirmation: false
            )
        }

        let avgReps = Int((Double(latest.sets.reduce(0) { $0 + $1.reps }) / Double(max(1, latest.sets.count))).rounded())
        let nextTargetReps = min(targetRepMax, max(targetRepMin, avgReps + 1))

        return ProgressionRecommendation(
            action: .increaseReps(targetReps: nextTargetReps),
            title: "Сохранить вес \(formatWeight(workingWeight)) кг",
            explanation: "Двойная прогрессия: удерживайте текущий вес и постарайтесь выполнить по \(nextTargetReps) повторений в каждом подходе.",
            requiresUserConfirmation: false
        )
    }

    private static func roundWeight(_ weight: Double, step: Double) -> Double {
        guard step > 0 else { return (weight * 2).rounded() / 2 }
        return (weight / step).rounded() * step
    }

    static func formatWeight(_ weight: Double) -> String {
        if weight.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(weight))
        }
        return String(format: "%.1f", weight)
    }
}
