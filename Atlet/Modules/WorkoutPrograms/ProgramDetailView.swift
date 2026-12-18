import SwiftData
import SwiftUI
import UniformTypeIdentifiers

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

    private struct MuscleVolumeItem: Identifiable {
        let muscle: MuscleGroup
        let sets: Int
        var id: MuscleGroup { muscle }
    }

    private var muscleSetDistribution: [MuscleVolumeItem] {
        var counts: [MuscleGroup: Int] = [:]
        for day in program.days {
            for ex in day.exercises {
                counts[ex.primaryMuscle, default: 0] += ex.workingSets
            }
        }
        return counts.map { MuscleVolumeItem(muscle: $0.key, sets: $0.value) }.sorted { $0.sets > $1.sets }
    }

    private var shareTextSummary: String {
        let dayLines = program.days.enumerated().map { idx, d in
            let list = d.exercises.map { "• \($0.exerciseName): \($0.workingSets)×\($0.repMin)-\($0.repMax)" }.joined(separator: "\n")
            return "День \(idx + 1): \(d.name)\n\(list)"
        }.joined(separator: "\n\n")
        return "\(program.name)\n\(program.daysPerWeek) дн/нед • \(program.durationWeeks) нед.\n\n\(program.programDescription)\n\n\(dayLines)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                // Hero cover card
                AtletCard(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ZStack(alignment: .bottomLeading) {
                            RetinaBundleImage(
                                relativePath: SeedMediaCatalog.shared.programCover(for: program),
                                fallbackSymbol: "dumbbell.fill",
                                maxPixelSize: 960,
                                contentMode: .fill
                            )
                            .frame(height: 185)
                            .frame(maxWidth: .infinity)
                            .clipped()

                            LinearGradient(
                                colors: [.clear, .black.opacity(0.76)],
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            HStack(spacing: 8) {
                                heroBadge(program.difficulty.displayName)
                                heroBadge("\(program.daysPerWeek) дн/нед")
                                heroBadge("\(program.durationWeeks) нед.")
                            }
                            .padding(14)
                        }

                        VStack(alignment: .leading, spacing: 10) {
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
                        .padding(14)
                    }
                }

                // Muscle Volume Breakdown
                if !muscleSetDistribution.isEmpty {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Недельный объём по мышцам")
                                .font(.headline)
                            let maxSets = max(1, muscleSetDistribution.first?.sets ?? 1)
                            ForEach(muscleSetDistribution.prefix(6)) { item in
                                HStack(spacing: 8) {
                                    Text(item.muscle.shortName)
                                        .font(.caption)
                                        .frame(width: 104, alignment: .leading)
                                    GeometryReader { g in
                                        RoundedRectangle(cornerRadius: 5)
                                            .fill(Color.atletAccent.opacity(0.85))
                                            .frame(width: g.size.width * CGFloat(item.sets) / CGFloat(maxSets), height: 8)
                                            .frame(maxHeight: .infinity, alignment: .center)
                                    }
                                    .frame(height: 14)
                                    Text("\(item.sets) подх.")
                                        .font(.caption2.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                            }
                        }
                    }
                }

                // Periodization status & progress
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Прогресс цикла")
                                .font(.headline)
                            Spacer()
                            Stepper("Неделя \(program.currentCycleWeek)/\(program.durationWeeks)", value: Binding(
                                get: { program.currentCycleWeek },
                                set: { newVal in
                                    program.currentCycleWeek = min(program.durationWeeks, max(1, newVal))
                                    program.updatedAt = Date()
                                    try? modelContext.save()
                                    HapticManager.shared.selection()
                                }
                            ))
                            .labelsHidden()
                        }

                        ProgressView(value: Double(program.currentCycleWeek) / Double(max(1, program.durationWeeks)))
                            .tint(cyclePrescription.isDeloadWeek ? Color.atletWarning : Color.atletAccent)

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
                        AtletSecondaryButton(title: program.sourceType == .builtIn ? "Клонировать" : "Редактировать", systemImage: "pencil") {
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

                // Days list with exercise thumbnails
                SectionHeaderView(title: "Тренировочные дни")

                ForEach(program.days) { day in
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(day.name)
                                    .font(.headline)
                                Spacer()
                                Button {
                                    HapticManager.shared.primaryButton()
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
                                let media = SeedMediaCatalog.shared.exerciseMedia(forKey: ex.exerciseKey)
                                HStack(spacing: 10) {
                                    RetinaBundleImage(
                                        relativePath: media.start,
                                        fallbackSymbol: ex.equipment.systemImage,
                                        maxPixelSize: 200,
                                        contentMode: .fill
                                    )
                                    .frame(width: 48, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(idx + 1). \(ex.exerciseName)")
                                            .font(.subheadline.weight(.medium))
                                            .lineLimit(1)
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
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareTextSummary) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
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

    private func heroBadge(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(.ultraThinMaterial)
            .foregroundStyle(.white)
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
