import SwiftData
import SwiftUI

struct ProgramBuilderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var exercisesCatalog: [ExerciseRecord]

    let existingProgram: WorkoutProgramRecord?

    @State private var name: String
    @State private var programDescription: String
    @State private var difficulty: ExperienceLevel
    @State private var goal: TrainingGoal
    @State private var splitType: SplitType
    @State private var periodizationType: PeriodizationType
    @State private var durationWeeks: Int
    @State private var days: [PlannedWorkoutDay]
    @State private var setAsActive: Bool

    @State private var pickingExerciseForDayIndex: Int?
    @State private var editingDayIndex: Int?

    init(program: WorkoutProgramRecord? = nil) {
        self.existingProgram = program
        _name = State(initialValue: program?.name ?? "Моя программа")
        _programDescription = State(initialValue: program?.programDescription ?? "")
        _difficulty = State(initialValue: program?.difficulty ?? .intermediate)
        _goal = State(initialValue: program?.goal ?? .hypertrophy)
        _splitType = State(initialValue: program?.splitType ?? .custom)
        _periodizationType = State(initialValue: program?.periodizationType ?? .linear)
        _durationWeeks = State(initialValue: program?.durationWeeks ?? 8)
        _days = State(initialValue: program?.days ?? [
            PlannedWorkoutDay(name: "Тренировочный день 1", exercises: [])
        ])
        _setAsActive = State(initialValue: program?.isActive ?? true)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Параметры программы") {
                    TextField("Название программы", text: $name)
                    TextField("Описание", text: $programDescription, axis: .vertical)
                        .lineLimit(2...4)
                    Picker("Уровень", selection: $difficulty) {
                        ForEach(ExperienceLevel.allCases) { lvl in
                            Text(lvl.displayName).tag(lvl)
                        }
                    }
                    Picker("Цель", selection: $goal) {
                        ForEach(TrainingGoal.allCases) { g in
                            Text(g.displayName).tag(g)
                        }
                    }
                    Picker("Система", selection: $splitType) {
                        ForEach(SplitType.allCases) { s in
                            Text(s.displayName).tag(s)
                        }
                    }
                    Picker("Периодизация", selection: $periodizationType) {
                        ForEach(PeriodizationType.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    Picker("Длительность цикла", selection: $durationWeeks) {
                        ForEach([4, 6, 8, 12], id: \.self) { w in
                            Text("\(w) недель").tag(w)
                        }
                    }
                    Toggle("Сделать активной программой", isOn: $setAsActive)
                }

                ForEach(Array(days.enumerated()), id: \.element.id) { dayIdx, day in
                    Section {
                        TextField("Название дня", text: Binding(
                            get: { days[dayIdx].name },
                            set: { days[dayIdx].name = $0 }
                        ))
                        .font(.headline)

                        ForEach(Array(day.exercises.enumerated()), id: \.element.id) { exIdx, ex in
                            NavigationLink {
                                PlannedExerciseConfigView(exercise: Binding(
                                    get: { days[dayIdx].exercises[exIdx] },
                                    set: { days[dayIdx].exercises[exIdx] = $0 }
                                ))
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(ex.exerciseName)
                                            .font(.subheadline.weight(.medium))
                                        if let ss = ex.supersetGroup, !ss.isEmpty {
                                            Text("СС \(ss)")
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.atletInfo.opacity(0.15))
                                                .foregroundStyle(Color.atletInfo)
                                                .clipShape(Capsule())
                                        }
                                        if ex.hasDropSet {
                                            Text("Дроп-сет")
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.atletWarning.opacity(0.15))
                                                .foregroundStyle(Color.atletWarning)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    Text("Разм: \(ex.warmupSets) • Раб: \(ex.workingSets) × \(ex.repMin)–\(ex.repMax) • Отдых \(ex.restSeconds)с • RIR \(ex.targetRIR)")
                                        .font(.caption)
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                            }
                        }
                        .onMove { source, dest in
                            days[dayIdx].exercises.move(fromOffsets: source, toOffset: dest)
                        }
                        .onDelete { offsets in
                            days[dayIdx].exercises.remove(atOffsets: offsets)
                        }

                        Button {
                            pickingExerciseForDayIndex = dayIdx
                        } label: {
                            Label("Добавить упражнение", systemImage: "plus.circle.fill")
                        }

                        HStack {
                            Button {
                                var duplicate = day
                                duplicate.id = UUID()
                                duplicate.name = "\(day.name) (Копия)"
                                days.insert(duplicate, at: dayIdx + 1)
                            } label: {
                                Label("Дублировать день", systemImage: "doc.on.doc")
                                    .font(.caption)
                            }
                            Spacer()
                            if days.count > 1 {
                                Button(role: .destructive) {
                                    days.remove(at: dayIdx)
                                } label: {
                                    Label("Удалить день", systemImage: "trash")
                                        .font(.caption)
                                }
                            }
                        }
                    } header: {
                        Text("День \(dayIdx + 1)")
                    }
                }

                Section {
                    Button {
                        days.append(PlannedWorkoutDay(name: "Тренировочный день \(days.count + 1)", exercises: []))
                    } label: {
                        Label("Добавить тренировочный день", systemImage: "calendar.badge.plus")
                    }
                }
            }
            .navigationTitle(existingProgram == nil ? "Конструктор программы" : "Редактирование")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    EditButton()
                    Button("Сохранить") {
                        saveProgram()
                    }
                    .fontWeight(.bold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(item: Binding(
                get: { pickingExerciseForDayIndex.map { BuilderDayIndex(index: $0) } },
                set: { pickingExerciseForDayIndex = $0?.index }
            )) { item in
                ExercisePickerSheet(catalog: exercisesCatalog) { picked in
                    guard days.indices.contains(item.index) else { return }
                    let planned = PlannedExercise(
                        exerciseKey: picked.key,
                        exerciseName: picked.name,
                        primaryMuscle: picked.primaryMuscle,
                        equipment: picked.equipment,
                        warmupSets: picked.isCompound ? 1 : 0,
                        workingSets: 3,
                        repMin: 8,
                        repMax: 12,
                        recommendedWeightKg: nil,
                        restSeconds: picked.isCompound ? 120 : 60,
                        targetRIR: 2
                    )
                    days[item.index].exercises.append(planned)
                }
            }
        }
    }

    private func saveProgram() {
        if setAsActive {
            let all = (try? modelContext.fetch(FetchDescriptor<WorkoutProgramRecord>())) ?? []
            for p in all { p.isActive = false }
        }

        let target = existingProgram ?? WorkoutProgramRecord()
        if existingProgram == nil {
            target.key = "custom_\(UUID().uuidString)"
            target.sourceType = .custom
            modelContext.insert(target)
        }

        target.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        target.programDescription = programDescription
        target.difficulty = difficulty
        target.goal = goal
        target.splitType = splitType
        target.periodizationType = periodizationType
        target.durationWeeks = durationWeeks
        target.daysPerWeek = max(1, days.count)
        target.requiredEquipment = Array(Set(days.flatMap(\.exercises).map(\.equipment)))
        target.isActive = setAsActive
        target.days = days
        target.updatedAt = Date()

        try? modelContext.save()
        HapticManager.shared.success()
        dismiss()
    }
}

private struct BuilderDayIndex: Identifiable {
    let index: Int
    var id: Int { index }
}

private struct PlannedExerciseConfigView: View {
    @Binding var exercise: PlannedExercise

    var body: some View {
        Form {
            Section("Упражнение") {
                Text(exercise.exerciseName)
                    .font(.headline)
            }

            Section("Подходы и повторения") {
                Stepper("Разминочных: \(exercise.warmupSets)", value: $exercise.warmupSets, in: 0...5)
                Stepper("Рабочих: \(exercise.workingSets)", value: $exercise.workingSets, in: 1...8)
                Stepper("Мин. повторений: \(exercise.repMin)", value: $exercise.repMin, in: 1...30)
                Stepper("Макс. повторений: \(exercise.repMax)", value: $exercise.repMax, in: exercise.repMin...35)
            }

            Section("Нагрузка и отдых") {
                HStack {
                    Text("Рекоменд. вес (кг)")
                    Spacer()
                    TextField("Не задан", value: $exercise.recommendedWeightKg, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
                Stepper("Отдых: \(exercise.restSeconds) сек", value: $exercise.restSeconds, in: 30...300, step: 15)
                Stepper("Целевой RIR (запас): \(exercise.targetRIR)", value: $exercise.targetRIR, in: 0...5)
            }

            Section("Методы и заметки") {
                TextField("Группа суперсета (напр. A или B)", text: Binding(
                    get: { exercise.supersetGroup ?? "" },
                    set: { exercise.supersetGroup = $0.isEmpty ? nil : $0 }
                ))
                Toggle("Включить дроп-сет в последнем подходе", isOn: $exercise.hasDropSet)
                TextField("Заметка", text: $exercise.notes, axis: .vertical)
                    .lineLimit(2...4)
            }
        }
        .navigationTitle("Настройка подхода")
        .navigationBarTitleDisplayMode(.inline)
    }
}
