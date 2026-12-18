import SwiftData
import SwiftUI

struct WorkoutSessionDetailView: View {
    @Environment(\.modelContext) private var modelContext
    let session: WorkoutSessionRecord

    @State private var isEditing = false
    @State private var editableExercises: [PerformedExercise] = []
    @State private var editableNotes: String = ""
    @State private var editableRPE: Double = 7.5

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                // Summary metrics
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    MetricTile(title: "Дата", value: session.finishedAt.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                    MetricTile(title: "Длительность", value: "\(session.durationSeconds / 60) мин", systemImage: "clock")
                    MetricTile(title: "Тоннаж", value: "\(Int(session.totalVolumeKg.rounded())) кг", systemImage: "scalemass.fill", accent: .atletSuccess)
                    MetricTile(title: "Сложность RPE", value: String(format: "%.1f / 10", isEditing ? editableRPE : session.subjectiveDifficultyRPE), systemImage: "flame.fill", accent: .atletWarning)
                }

                if isEditing {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Редактирование RPE и заметки")
                                .font(.headline)
                            Slider(value: $editableRPE, in: 1...10, step: 0.5)
                            TextField("Заметки к тренировке", text: $editableNotes, axis: .vertical)
                                .lineLimit(2...5)
                        }
                    }
                } else if !session.notes.isEmpty {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Заметки")
                                .font(.headline)
                            Text(session.notes)
                                .font(.subheadline)
                                .foregroundStyle(Color.atletTextSecondary)
                        }
                    }
                }

                let displayed = isEditing ? editableExercises : session.exercises
                ForEach(Array(displayed.enumerated()), id: \.element.id) { exIdx, ex in
                    AtletCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(ex.exerciseName)
                                    .font(.headline)
                                    .strikethrough(ex.isSkipped)
                                Spacer()
                                if ex.isSkipped {
                                    Text("Пропущено")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.atletWarning.opacity(0.15))
                                        .foregroundStyle(Color.atletWarning)
                                        .clipShape(Capsule())
                                }
                            }

                            ForEach(Array(ex.sets.enumerated()), id: \.element.id) { setIdx, s in
                                HStack {
                                    Text(s.setType == .working ? "Подход \(s.setNumber)" : s.setType.displayName)
                                        .font(.caption)
                                        .foregroundStyle(Color.atletTextSecondary)
                                    Spacer()
                                    if isEditing {
                                        TextField("Вес", value: Binding(
                                            get: {
                                                guard editableExercises.indices.contains(exIdx),
                                                      editableExercises[exIdx].sets.indices.contains(setIdx) else { return 0 }
                                                return editableExercises[exIdx].sets[setIdx].weightKg
                                            },
                                            set: { newValue in
                                                guard editableExercises.indices.contains(exIdx),
                                                      editableExercises[exIdx].sets.indices.contains(setIdx) else { return }
                                                editableExercises[exIdx].sets[setIdx].weightKg = max(0, newValue)
                                            }
                                        ), format: .number)
                                            .keyboardType(.decimalPad)
                                            .multilineTextAlignment(.center)
                                            .frame(width: 64)
                                            .padding(4)
                                            .background(Color.atletSecondarySurface)
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                        Text("кг ×")
                                            .font(.caption)
                                        TextField("Повт.", value: Binding(
                                            get: {
                                                guard editableExercises.indices.contains(exIdx),
                                                      editableExercises[exIdx].sets.indices.contains(setIdx) else { return 0 }
                                                return editableExercises[exIdx].sets[setIdx].reps
                                            },
                                            set: { newValue in
                                                guard editableExercises.indices.contains(exIdx),
                                                      editableExercises[exIdx].sets.indices.contains(setIdx) else { return }
                                                editableExercises[exIdx].sets[setIdx].reps = max(0, newValue)
                                            }
                                        ), format: .number)
                                            .keyboardType(.numberPad)
                                            .multilineTextAlignment(.center)
                                            .frame(width: 48)
                                            .padding(4)
                                            .background(Color.atletSecondarySurface)
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                    } else {
                                        HStack(spacing: 6) {
                                            if s.isPersonalRecord {
                                                Label("Рекорд", systemImage: "trophy.fill")
                                                    .font(.caption2.weight(.bold))
                                                    .foregroundStyle(Color.atletWarning)
                                            }
                                            Text("\(ProgressionAnalyzer.formatWeight(s.weightKg)) кг × \(s.reps)")
                                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                                .foregroundStyle(s.isCompleted ? Color.atletTextPrimary : Color.atletTextSecondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle(session.dayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(isEditing ? "Сохранить" : "Изменить") {
                    if isEditing {
                        saveEdits()
                    } else {
                        editableExercises = session.exercises
                        editableNotes = session.notes
                        editableRPE = session.subjectiveDifficultyRPE
                        isEditing = true
                    }
                }
                .fontWeight(.semibold)
            }
        }
    }

    private func saveEdits() {
        session.exercises = editableExercises
        session.notes = editableNotes
        session.subjectiveDifficultyRPE = editableRPE
        session.totalVolumeKg = StrengthMetricsCalculator.sessionTonnage(exercises: editableExercises)
        session.updatedAt = Date()
        try? modelContext.save()
        isEditing = false
        HapticManager.shared.success()
    }
}
