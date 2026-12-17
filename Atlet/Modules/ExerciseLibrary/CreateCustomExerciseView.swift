import SwiftData
import SwiftUI

struct CreateCustomExerciseView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name = ""
    @State private var primaryMuscle: MuscleGroup = .chest
    @State private var equipment: Equipment = .dumbbell
    @State private var pattern: MovementPattern = .horizontalPush
    @State private var difficulty: ExperienceLevel = .beginner
    @State private var isCompound = true
    @State private var weightStep: Double = 2.0
    @State private var safetyNotes = ""
    @State private var techniqueNote = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Основная информация") {
                    TextField("Название упражнения", text: $name)
                    Picker("Основная группа мышц", selection: $primaryMuscle) {
                        ForEach(MuscleGroup.allCases) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    Picker("Оборудование", selection: $equipment) {
                        ForEach(Equipment.allCases) { eq in
                            Text(eq.displayName).tag(eq)
                        }
                    }
                    .onChange(of: equipment) { _, newValue in
                        weightStep = newValue.defaultIncrementKg
                    }
                    Picker("Тип движения", selection: $pattern) {
                        ForEach(MovementPattern.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    Picker("Сложность", selection: $difficulty) {
                        ForEach(ExperienceLevel.allCases) { d in
                            Text(d.displayName).tag(d)
                        }
                    }
                    Toggle("Многосуставное (базовое)", isOn: $isCompound)
                }

                Section("Прогрессия и техника") {
                    Stepper("Минимальный шаг веса: \(ProgressionAnalyzer.formatWeight(weightStep)) кг", value: $weightStep, in: 0...10, step: 0.5)
                    TextField("Краткое описание техники", text: $techniqueNote, axis: .vertical)
                        .lineLimit(2...5)
                    TextField("Рекомендации по безопасности", text: $safetyNotes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Новое упражнение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Сохранить") {
                        saveExercise()
                    }
                    .fontWeight(.bold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func saveExercise() {
        let record = ExerciseRecord()
        record.key = "custom_ex_\(UUID().uuidString)"
        record.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        record.primaryMuscle = primaryMuscle
        record.equipment = equipment
        record.movementPattern = pattern
        record.difficulty = difficulty
        record.isCompound = isCompound
        record.minWeightIncrementKg = weightStep
        record.techniqueSteps = techniqueNote.isEmpty ? ["Выполняйте движение под контролем в комфортной амплитуде."] : [techniqueNote]
        record.commonMistakes = ["Резкие рывки и потеря контроля в негативной фазе."]
        record.safetyNotes = safetyNotes
        record.isCustom = true
        modelContext.insert(record)
        try? modelContext.save()
        HapticManager.shared.success()
        dismiss()
    }
}
