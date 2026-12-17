import Foundation

struct CycleWeekPrescription {
    let weekNumber: Int
    let totalWeeks: Int
    let phaseName: String
    let phaseGoal: String
    let volumeMultiplier: Double
    let intensityDescription: String
    let recommendedRIRRange: ClosedRange<Int>
    let isDeloadWeek: Bool
}

enum PeriodizationEngine {
    static func prescription(
        for programType: PeriodizationType,
        week: Int,
        totalWeeks: Int,
        isMinor: Bool
    ) -> CycleWeekPrescription {
        let clampedTotal = max(1, totalWeeks)
        let clampedWeek = min(max(1, week), clampedTotal)
        let progress = Double(clampedWeek) / Double(clampedTotal)

        // Automatic scheduled deload on final week of >=6-week cycles (or week 6 of 12-week)
        let isDeload = programType == .deload
            || (clampedTotal >= 8 && clampedWeek == clampedTotal)
            || (clampedTotal == 12 && clampedWeek == 6)

        if isDeload {
            return CycleWeekPrescription(
                weekNumber: clampedWeek,
                totalWeeks: clampedTotal,
                phaseName: "Разгрузочная неделя (Deload)",
                phaseGoal: "Снятие накопленной усталости связок и ЦНС при сохранении техники",
                volumeMultiplier: 0.6,
                intensityDescription: "Уменьшите число подходов на 35–40% или снизьте рабочий вес на 10–15%",
                recommendedRIRRange: 3...4,
                isDeloadWeek: true
            )
        }

        let minSafeRIR = isMinor ? 2 : 1

        switch programType {
        case .linear:
            if progress <= 0.4 {
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Базовая адаптация",
                    phaseGoal: "Закрепление техники и накопление базового тренировочного объёма",
                    volumeMultiplier: 1.0,
                    intensityDescription: "Умеренная интенсивность с запасом \(minSafeRIR + 1)–\(minSafeRIR + 2) повторения",
                    recommendedRIRRange: (minSafeRIR + 1)...(minSafeRIR + 2),
                    isDeloadWeek: false
                )
            } else if progress <= 0.8 {
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Прогрессивный рост",
                    phaseGoal: "Плавное повышение рабочих весов и повторений",
                    volumeMultiplier: 1.05,
                    intensityDescription: "Целевое усилие \(minSafeRIR)–\(minSafeRIR + 1) RIR",
                    recommendedRIRRange: minSafeRIR...(minSafeRIR + 1),
                    isDeloadWeek: false
                )
            } else {
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Пиковая реализация",
                    phaseGoal: "Фиксация новых рабочих максимумов в выбранном диапазоне",
                    volumeMultiplier: 0.95,
                    intensityDescription: "Высокая концентрация в подходах с запасом \(minSafeRIR) RIR",
                    recommendedRIRRange: minSafeRIR...(minSafeRIR + 1),
                    isDeloadWeek: false
                )
            }

        case .undulating:
            let cyclePos = (clampedWeek - 1) % 3
            switch cyclePos {
            case 0:
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Объёмно-метаболическая волна",
                    phaseGoal: "Увеличение времени под нагрузкой и выносливости мышц",
                    volumeMultiplier: 1.1,
                    intensityDescription: "Умеренные веса, верхняя граница повторений, \(minSafeRIR + 1) RIR",
                    recommendedRIRRange: (minSafeRIR + 1)...(minSafeRIR + 2),
                    isDeloadWeek: false
                )
            case 1:
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Смешанная волна гипертрофии",
                    phaseGoal: "Баланс механического напряжения и объёма",
                    volumeMultiplier: 1.0,
                    intensityDescription: "Средний диапазон повторений, \(minSafeRIR)–\(minSafeRIR + 1) RIR",
                    recommendedRIRRange: minSafeRIR...(minSafeRIR + 1),
                    isDeloadWeek: false
                )
            default:
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Силовая волна",
                    phaseGoal: "Повышение рабочих весов в многосуставных упражнениях",
                    volumeMultiplier: 0.9,
                    intensityDescription: "Нижняя граница повторений, максимальный фокус на технике (\(minSafeRIR) RIR)",
                    recommendedRIRRange: minSafeRIR...(minSafeRIR + 1),
                    isDeloadWeek: false
                )
            }

        case .block:
            if progress <= 0.4 {
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Блок 1: Накопление объёма",
                    phaseGoal: "Постепенный рост количества качественных рабочих подходов",
                    volumeMultiplier: 1.1,
                    intensityDescription: "Запас 2–3 RIR для высокой переносимости объёма",
                    recommendedRIRRange: max(2, minSafeRIR)...3,
                    isDeloadWeek: false
                )
            } else if progress <= 0.78 {
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Блок 2: Трансформация",
                    phaseGoal: "Перевод объёма в рост рабочих весов",
                    volumeMultiplier: 1.0,
                    intensityDescription: "Снижение повторений на 1–2 и повышение веса (\(minSafeRIR)–2 RIR)",
                    recommendedRIRRange: minSafeRIR...2,
                    isDeloadWeek: false
                )
            } else {
                return CycleWeekPrescription(
                    weekNumber: clampedWeek,
                    totalWeeks: clampedTotal,
                    phaseName: "Блок 3: Реализация",
                    phaseGoal: "Закрепление силового и гипертрофийного результата цикла",
                    volumeMultiplier: 0.85,
                    intensityDescription: "Уменьшенный объём, высокая точность подходов (\(minSafeRIR) RIR)",
                    recommendedRIRRange: minSafeRIR...(minSafeRIR + 1),
                    isDeloadWeek: false
                )
            }

        case .strengthCycle:
            return CycleWeekPrescription(
                weekNumber: clampedWeek,
                totalWeeks: clampedTotal,
                phaseName: "Силовой этап (неделя \(clampedWeek) из \(clampedTotal))",
                phaseGoal: "Повышение нейромышечной эффективности в базовых движениях",
                volumeMultiplier: progress > 0.7 ? 0.9 : 1.0,
                intensityDescription: "Работа в 4–6 повторениях с полноценным отдыхом 2.5–3 мин (\(max(2, minSafeRIR)) RIR)",
                recommendedRIRRange: max(2, minSafeRIR)...3,
                isDeloadWeek: false
            )

        case .hypertrophyCycle:
            return CycleWeekPrescription(
                weekNumber: clampedWeek,
                totalWeeks: clampedTotal,
                phaseName: "Цикл гипертрофии (неделя \(clampedWeek) из \(clampedTotal))",
                phaseGoal: "Целевой рост мышечного объёма в контролируемой амплитуде",
                volumeMultiplier: 1.0 + (progress * 0.12),
                intensityDescription: "8–15 повторений с акцентом на технику и \(minSafeRIR)–2 RIR",
                recommendedRIRRange: minSafeRIR...2,
                isDeloadWeek: false
            )

        case .deload:
            return CycleWeekPrescription(
                weekNumber: clampedWeek,
                totalWeeks: clampedTotal,
                phaseName: "Разгрузочный режим",
                phaseGoal: "Восстановление",
                volumeMultiplier: 0.6,
                intensityDescription: "Лёгкие подходы",
                recommendedRIRRange: 3...4,
                isDeloadWeek: true
            )
        }
    }
}
