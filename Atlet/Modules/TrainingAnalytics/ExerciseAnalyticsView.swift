import Charts
import SwiftData
import SwiftUI

struct ExerciseAnalyticsView: View {
    @Query private var exercisesCatalog: [ExerciseRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .ascending) private var sessions: [WorkoutSessionRecord]

    @State private var selectedExerciseKey: String = ""

    private struct Point: Identifiable {
        let id = UUID()
        let date: Date
        let maxWeight: Double
        let bestReps: Int
        let e1rm: Double
        let tonnage: Double
    }

    private struct PerformedExerciseOption: Identifiable {
        let key: String
        let name: String
        var id: String { key }
    }

    private var performedExercisesList: [PerformedExerciseOption] {
        var map: [String: String] = [:]
        for session in sessions {
            for ex in session.exercises where !ex.isSkipped {
                map[ex.exerciseKey] = ex.exerciseName
            }
        }
        return map.map { PerformedExerciseOption(key: $0.key, name: $0.value) }.sorted { $0.name < $1.name }
    }

    private var points: [Point] {
        guard !selectedExerciseKey.isEmpty else { return [] }
        return sessions.compactMap { session in
            guard let ex = session.exercises.first(where: { $0.exerciseKey == selectedExerciseKey && !$0.isSkipped }) else {
                return nil
            }
            let working = ex.sets.filter { $0.isCompleted && $0.setType != .warmup }
            guard !working.isEmpty else { return nil }
            let maxW = working.map(\.weightKg).max() ?? 0
            let bestReps = working.map(\.reps).max() ?? 0
            let bestE1RM = working.map { StrengthMetricsCalculator.estimated1RM(weightKg: $0.weightKg, reps: $0.reps).averageKg }.max() ?? 0
            let tonnage = working.reduce(0.0) { $0 + $1.weightKg * Double($1.reps) }
            return Point(date: session.finishedAt, maxWeight: maxW, bestReps: bestReps, e1rm: bestE1RM, tonnage: tonnage)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                if performedExercisesList.isEmpty {
                    EmptyStateCard(
                        title: "Пока нет статистики по упражнениям",
                        message: "Проведите и сохраните хотя бы одну тренировку, чтобы отслеживать динамику по каждому движению.",
                        systemImage: "chart.xyaxis.line"
                    )
                } else {
                    AtletCard {
                        Picker("Упражнение", selection: $selectedExerciseKey) {
                            ForEach(performedExercisesList) { item in
                                Text(item.name).tag(item.key)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    if let latest = points.last {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            MetricTile(title: "Макс. рабочий вес", value: "\(ProgressionAnalyzer.formatWeight(latest.maxWeight)) кг", systemImage: "dumbbell.fill")
                            MetricTile(title: "Расчётный 1ПМ*", value: "\(ProgressionAnalyzer.formatWeight(latest.e1rm)) кг", systemImage: "sparkles", accent: .atletInfo)
                        }

                        InlineBannerView(
                            kind: .info,
                            title: "Ограничение точности 1ПМ",
                            message: "*Расчётный одноповторный максимум вычисляется по формулам Epley и Brzycki. Это ориентир, а не фактически поднятый максимальный вес."
                        )
                    }

                    if points.count >= 2 {
                        AtletCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Динамика рабочего веса (кг)")
                                    .font(.headline)
                                Chart(points) { pt in
                                    LineMark(x: .value("Дата", pt.date), y: .value("Вес", pt.maxWeight))
                                        .foregroundStyle(Color.atletAccent)
                                    PointMark(x: .value("Дата", pt.date), y: .value("Вес", pt.maxWeight))
                                        .foregroundStyle(Color.atletAccent)
                                }
                                .frame(height: 180)
                            }
                        }

                        AtletCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Расчётный 1ПМ (кг)")
                                    .font(.headline)
                                Chart(points) { pt in
                                    AreaMark(x: .value("Дата", pt.date), y: .value("1ПМ", pt.e1rm))
                                        .foregroundStyle(Color.atletInfo.opacity(0.18))
                                    LineMark(x: .value("Дата", pt.date), y: .value("1ПМ", pt.e1rm))
                                        .foregroundStyle(Color.atletInfo)
                                }
                                .frame(height: 180)
                            }
                        }

                        AtletCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Динамика повторений")
                                    .font(.headline)
                                Chart(points) { pt in
                                    BarMark(x: .value("Дата", pt.date), y: .value("Повт.", pt.bestReps))
                                        .foregroundStyle(Color.atletSuccess)
                                }
                                .frame(height: 150)
                            }
                        }
                    } else {
                        InlineBannerView(
                            kind: .info,
                            title: "Недостаточно точек для графика",
                            message: "Зафиксируйте это упражнение минимум на 2 тренировках."
                        )
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle("По упражнениям")
        .onAppear {
            if selectedExerciseKey.isEmpty, let first = performedExercisesList.first {
                selectedExerciseKey = first.key
            }
        }
    }
}
