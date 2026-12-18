import Charts
import SwiftData
import SwiftUI

struct ExerciseDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    let exercise: ExerciseRecord

    @Query private var allExercises: [ExerciseRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var sessions: [WorkoutSessionRecord]
    @Query private var personalRecords: [PersonalRecordEntity]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var addedToast = false

    private struct WeightPoint: Identifiable {
        let id = UUID()
        let date: Date
        let maxWeight: Double
        let e1rm: Double
    }

    private var exerciseHistory: [(date: Date, dayName: String, sets: [PerformedSet])] {
        sessions.compactMap { session in
            guard let ex = session.exercises.first(where: { $0.exerciseKey == exercise.key && !$0.isSkipped }) else {
                return nil
            }
            let working = ex.sets.filter { $0.isCompleted && $0.setType != .warmup }
            return working.isEmpty ? nil : (date: session.finishedAt, dayName: session.dayName, sets: working)
        }
    }

    private var chartPoints: [WeightPoint] {
        exerciseHistory.reversed().compactMap { entry in
            guard let bestSet = entry.sets.max(by: { $0.weightKg < $1.weightKg }), bestSet.weightKg > 0 else {
                return nil
            }
            let est = StrengthMetricsCalculator.estimated1RM(weightKg: bestSet.weightKg, reps: bestSet.reps).averageKg
            return WeightPoint(date: entry.date, maxWeight: bestSet.weightKg, e1rm: est)
        }
    }

    private var maxWeightPR: PersonalRecordEntity? {
        personalRecords
            .filter { $0.exerciseKey == exercise.key && $0.recordType == .maxWeight }
            .max(by: { $0.value < $1.value })
    }

    private var alternatives: [ExerciseRecord] {
        let byKey = Dictionary(uniqueKeysWithValues: allExercises.map { ($0.key, $0) })
        return exercise.alternativeIds.compactMap { byKey[$0] }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                // Visual start/end demonstration
                ExerciseVisualDemoView(
                    exerciseKey: exercise.key,
                    equipmentFallbackIcon: exercise.equipment.systemImage,
                    height: 240
                )

                // Header card
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(exercise.equipment.displayName, systemImage: exercise.equipment.systemImage)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.atletAccent.opacity(0.12))
                                .foregroundStyle(Color.atletAccent)
                                .clipShape(Capsule())

                            Text(exercise.difficulty.displayName)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.atletSecondarySurface)
                                .clipShape(Capsule())

                            Spacer()

                            Button {
                                exercise.isFavorite.toggle()
                                try? modelContext.save()
                                HapticManager.shared.selection()
                            } label: {
                                Image(systemName: exercise.isFavorite ? "star.fill" : "star")
                                    .font(.title3)
                                    .foregroundStyle(exercise.isFavorite ? Color.atletWarning : Color.atletTextSecondary)
                            }
                        }

                        Text("Основная мышца: \(exercise.primaryMuscle.displayName)")
                            .font(.subheadline.weight(.semibold))
                        if !exercise.secondaryMuscles.isEmpty {
                            Text("Дополнительные: \(exercise.secondaryMuscles.map(\.shortName).joined(separator: ", "))")
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                        }

                        AtletPrimaryButton(
                            title: addedToast ? "Добавлено в активную тренировку" : "Добавить в тренировку",
                            systemImage: addedToast ? "checkmark.circle.fill" : "plus.circle.fill",
                            tint: addedToast ? .atletSuccess : .atletAccent
                        ) {
                            if !workoutManager.hasActiveSession {
                                workoutManager.startQuickEmptyWorkout(settings: settingsList.first)
                            }
                            workoutManager.addExercise(exercise, history: sessions)
                            HapticManager.shared.success()
                            addedToast = true
                        }
                    }
                }

                // Anatomical visualization
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Работающие мышцы")
                            .font(.headline)
                        AnatomicalMuscleMapView(
                            mode: .exerciseFocus(primary: exercise.primaryMuscle, secondary: exercise.secondaryMuscles),
                            gender: profiles.first?.gender ?? .male
                        )
                    }
                }

                // PR & Chart
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Личный рекорд и динамика")
                                .font(.headline)
                            Spacer()
                            if let pr = maxWeightPR {
                                Text("\(ProgressionAnalyzer.formatWeight(pr.weightKg)) кг × \(pr.reps)")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(Color.atletSuccess)
                            } else {
                                Text("Пока нет записей")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                        }

                        if chartPoints.count >= 2 {
                            Chart(chartPoints) { pt in
                                AreaMark(
                                    x: .value("Дата", pt.date),
                                    y: .value("Вес", pt.maxWeight)
                                )
                                .foregroundStyle(Color.atletAccent.opacity(0.16))
                                LineMark(
                                    x: .value("Дата", pt.date),
                                    y: .value("Вес", pt.maxWeight)
                                )
                                .foregroundStyle(Color.atletAccent)
                                PointMark(
                                    x: .value("Дата", pt.date),
                                    y: .value("Вес", pt.maxWeight)
                                )
                                .foregroundStyle(Color.atletAccent)
                            }
                            .frame(height: 170)
                        } else {
                            Text("Выполните упражнение минимум на 2 тренировках, чтобы увидеть график изменения рабочих весов.")
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                        }
                    }
                }

                // Technique steps
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Пошаговая техника")
                            .font(.headline)
                        ForEach(Array(exercise.techniqueSteps.enumerated()), id: \.offset) { idx, step in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(idx + 1)")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 22, height: 22)
                                    .background(Color.atletAccent.opacity(0.14))
                                    .foregroundStyle(Color.atletAccent)
                                    .clipShape(Circle())
                                Text(step)
                                    .font(.subheadline)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                // Common mistakes & safety
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Распространённые ошибки")
                            .font(.headline)
                        ForEach(exercise.commonMistakes, id: \.self) { mistake in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Color.atletDanger)
                                    .font(.caption)
                                    .padding(.top, 3)
                                Text(mistake)
                                    .font(.subheadline)
                            }
                        }

                        if !exercise.safetyNotes.isEmpty {
                            Divider()
                            InlineBannerView(
                                kind: .warning,
                                title: "Безопасность",
                                message: exercise.safetyNotes
                            )
                        }
                    }
                }

                // Alternatives
                if !alternatives.isEmpty {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Альтернативные упражнения")
                                .font(.headline)
                            ForEach(alternatives) { alt in
                                NavigationLink {
                                    ExerciseDetailView(exercise: alt)
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(alt.name)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(Color.atletTextPrimary)
                                            Text("\(alt.equipment.displayName) • \(alt.difficulty.displayName)")
                                                .font(.caption)
                                                .foregroundStyle(Color.atletTextSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(Color.atletTextSecondary)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                    }
                }

                // Recent history
                if !exerciseHistory.isEmpty {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("История выполнения")
                                .font(.headline)
                            ForEach(Array(exerciseHistory.prefix(5).enumerated()), id: \.offset) { _, entry in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                                            .font(.caption.weight(.semibold))
                                        Text("• \(entry.dayName)")
                                            .font(.caption)
                                            .foregroundStyle(Color.atletTextSecondary)
                                    }
                                    Text(entry.sets.map { "\(ProgressionAnalyzer.formatWeight($0.weightKg)) кг × \($0.reps)" }.joined(separator: "  |  "))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                                if entry.date != exerciseHistory.prefix(5).last?.date {
                                    Divider()
                                }
                            }
                        }
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
