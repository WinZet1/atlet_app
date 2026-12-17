import SwiftData
import SwiftUI

struct ProgramDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @Query private var allPrograms: [WorkoutProgramRecord]
    @Query private var exercisesCatalog: [ExerciseRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var history: [WorkoutSessionRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    let program: WorkoutProgramRecord

    @State private var editingProgram: WorkoutProgramRecord?
    @State private var exportDocument: AtletJSONDocument?
    @State private var showExporter = false

    private var isMinor: Bool { profiles.first?.isMinor ?? false }

    private var cyclePrescription: CycleWeekPrescription {
        PeriodizationEngine.prescription(
            for: program.periodizationType,
            week: program.currentCycleWeek,
            totalWeeks: program.durationWeeks,
            isMinor: isMinor
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                // Summary card
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            badge(program.difficulty.displayName, color: .atletAccent)
                            badge("\(program.daysPerWeek) дн/нед", color: .atletInfo)
                            badge("\(program.durationWeeks) нед.", color: .atletSuccess)
                        }

                        Text(program.programDescription)
                            .font(.subheadline)
                            .foregroundStyle(Color.atletTextPrimary)

                        if !program.rationale.isEmpty {
                            Divider()
                            Text("Почему подходит")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.atletTextSecondary)
                            Text(program.rationale)
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                        }

                        Divider()

                        LabeledContent("Цель", value: program.goal.displayName)
                            .font(.caption)
                        LabeledContent("Система", value: program.splitType.displayName)
                            .font(.caption)
                        LabeledContent("Оборудование", value: program.requiredEquipment.map(\.displayName).joined(separator: ", "))
                            .font(.caption)
                    }
                }

                // Periodization status
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Периодизация и цикл")
                                .font(.headline)
                            Spacer()
                            Stepper("Неделя \(program.currentCycleWeek)/\(program.durationWeeks)", value: Binding(
                                get: { program.currentCycleWeek },
                                set: { newVal in
                                    program.currentCycleWeek = min(program.durationWeeks, max(1, newVal))
                                    program.updatedAt = Date()
                                    try? modelContext.save()
                                }
                            ))
                            .labelsHidden()
                        }

                        Text("Неделя \(cyclePrescription.weekNumber) из \(cyclePrescription.totalWeeks): \(cyclePrescription.phaseName)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(cyclePrescription.isDeloadWeek ? Color.atletWarning : Color.atletAccent)

                        Text(cyclePrescription.phaseGoal)
                            .font(.caption)
                            .foregroundStyle(Color.atletTextSecondary)

                        Text("Рекомендация: \(cyclePrescription.intensityDescription)")
                            .font(.caption)
                            .foregroundStyle(Color.atletTextPrimary)

                        if !program.progressionPrinciple.isEmpty {
                            Text("Прогрессия: \(program.progressionPrinciple)")
                                .font(.caption2)
                                .foregroundStyle(Color.atletTextSecondary)
                        }
                    }
                }

                // Actions
                VStack(spacing: 10) {
                    if !program.isActive {
                        AtletPrimaryButton(title: "Сделать активной программой", systemImage: "checkmark.circle.fill") {
                            activateProgram()
                        }
                    } else {
                        InlineBannerView(
                            kind: .success,
                            title: "Активная программа",
                            message: "Эта программа используется на главном экране и в рекомендациях."
                        )
                    }

                    HStack(spacing: 10) {
                        AtletSecondaryButton(title: program.sourceType == .builtIn ? "Клонировать и изменить" : "Редактировать", systemImage: "pencil") {
                            if program.sourceType == .builtIn {
                                editingProgram = cloneProgram(makeActive: false)
                            } else {
                                editingProgram = program
                            }
                        }

                        AtletSecondaryButton(title: "Экспорт JSON", systemImage: "square.and.arrow.up") {
                            if let data = try? BackupService.exportProgramData(program) {
                                exportDocument = AtletJSONDocument(data: data)
                                showExporter = true
                            }
                        }
                    }
                }

                // Days list
                SectionHeaderView(title: "Тренировочные дни")

                ForEach(program.days) { day in
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(day.name)
                                    .font(.headline)
                                Spacer()
                                Button {
                                    workoutManager.startWorkout(
                                        program: program,
                                        day: day,
                                        exerciseCatalog: exercisesCatalog,
                                        history: history,
                                        settings: settingsList.first
                                    )
                                } label: {
                                    Label("Начать", systemImage: "play.fill")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.atletAccent)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }

                            ForEach(Array(day.exercises.enumerated()), id: \.element.id) { idx, ex in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("\(idx + 1).")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Color.atletTextSecondary)
                                        .frame(width: 20, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ex.exerciseName)
                                            .font(.subheadline.weight(.medium))
                                        Text("\(ex.workingSets) × \(ex.repMin)–\(ex.repMax) повт. • отдых \(ex.restSeconds) с • RIR \(ex.targetRIR)")
                                            .font(.caption)
                                            .foregroundStyle(Color.atletTextSecondary)
                                    }
                                    Spacer()
                                }
                            }
                        }
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle(program.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editingProgram) { prog in
            ProgramBuilderView(program: prog)
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "\(program.name).json"
        ) { _ in }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.14))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }

    private func activateProgram() {
        for p in allPrograms {
            p.isActive = (p.id == program.id)
        }
        program.cycleStartDate = Date()
        try? modelContext.save()
        HapticManager.shared.success()
    }

    private func cloneProgram(makeActive: Bool) -> WorkoutProgramRecord {
        let copy = WorkoutProgramRecord()
        copy.key = "custom_\(UUID().uuidString)"
        copy.name = "\(program.name) (Копия)"
        copy.programDescription = program.programDescription
        copy.rationale = program.rationale
        copy.difficulty = program.difficulty
        copy.goal = program.goal
        copy.splitType = program.splitType
        copy.periodizationType = program.periodizationType
        copy.durationWeeks = program.durationWeeks
        copy.daysPerWeek = program.daysPerWeek
        copy.requiredEquipment = program.requiredEquipment
        copy.progressionPrinciple = program.progressionPrinciple
        copy.adultOnly = program.adultOnly
        copy.sourceType = .custom
        copy.isActive = makeActive
        copy.days = program.days
        modelContext.insert(copy)
        try? modelContext.save()
        return copy
    }
}
