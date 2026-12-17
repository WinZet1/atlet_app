import SwiftData
import SwiftUI

struct AutoGeneratorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @Query private var exercisesCatalog: [ExerciseRecord]
    @Query private var allPrograms: [WorkoutProgramRecord]

    @State private var selectedSplit: SplitType? = nil
    @State private var daysPerWeek: Int = 3
    @State private var sessionMinutes: Int = 60
    @State private var durationWeeks: Int = 8
    @State private var selectedGoal: TrainingGoal = .hypertrophy
    @State private var selectedPeriodization: PeriodizationType = .linear
    @State private var generatedPreview: WorkoutProgramRecord?

    private var profile: UserProfile {
        if let first = profiles.first { return first }
        let p = UserProfile()
        return p
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Параметры генерации") {
                    Picker("Тренировочная цель", selection: $selectedGoal) {
                        ForEach(TrainingGoal.availableGoals(forAge: profile.age)) { goal in
                            Text(goal.displayName).tag(goal)
                        }
                    }

                    Picker("Тренировочная система", selection: Binding(
                        get: { selectedSplit ?? .fullBody },
                        set: { selectedSplit = $0 }
                    )) {
                        ForEach(SplitType.allCases.filter { $0 != .custom }) { split in
                            Text(split.displayName).tag(split)
                        }
                    }

                    Stepper("Тренировок в неделю: \(daysPerWeek)", value: $daysPerWeek, in: 2...6)
                    Stepper("Длительность занятия: \(sessionMinutes) мин", value: $sessionMinutes, in: 30...120, step: 10)

                    Picker("Длительность цикла", selection: $durationWeeks) {
                        ForEach([4, 6, 8, 12], id: \.self) { w in
                            Text("\(w) недель").tag(w)
                        }
                    }

                    Picker("Периодизация", selection: $selectedPeriodization) {
                        ForEach(PeriodizationType.allCases.filter { $0 != .deload }) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                }

                Section {
                    AtletPrimaryButton(title: "Сгенерировать программу", systemImage: "wand.and.stars") {
                        generate()
                    }
                }

                if let preview = generatedPreview {
                    Section("Предпросмотр и обоснование") {
                        Text(preview.name)
                            .font(.headline)
                        Text(preview.rationale)
                            .font(.caption)
                            .foregroundStyle(Color.atletTextSecondary)

                        ForEach(preview.days) { day in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(day.name)
                                    .font(.subheadline.weight(.semibold))
                                ForEach(day.exercises) { ex in
                                    Text("• \(ex.exerciseName): \(ex.workingSets)×\(ex.repMin)–\(ex.repMax) (RIR \(ex.targetRIR))")
                                        .font(.caption)
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                            }
                            .padding(.vertical, 3)
                        }

                        AtletPrimaryButton(title: "Сохранить и активировать", systemImage: "checkmark.circle.fill", tint: .atletSuccess) {
                            saveGenerated(preview)
                        }
                    }
                }
            }
            .onAppear {
                daysPerWeek = profile.trainingDaysPerWeek
                sessionMinutes = profile.sessionDurationMinutes
                selectedGoal = profile.primaryGoal
            }
            .navigationTitle("Умный конструктор")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private func generate() {
        let req = ProgramGenerationRequest(
            profile: profile,
            preferredSplit: selectedSplit,
            daysPerWeekOverride: daysPerWeek,
            sessionDurationOverride: sessionMinutes,
            goalOverride: selectedGoal,
            periodizationOverride: selectedPeriodization,
            durationWeeks: durationWeeks
        )
        generatedPreview = WorkoutProgramGenerator.generateProgram(request: req, catalog: exercisesCatalog)
        HapticManager.shared.success()
    }

    private func saveGenerated(_ program: WorkoutProgramRecord) {
        for p in allPrograms { p.isActive = false }
        program.isActive = true
        modelContext.insert(program)
        try? modelContext.save()
        HapticManager.shared.success()
        dismiss()
    }
}
