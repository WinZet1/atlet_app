import SwiftData
import SwiftUI

struct ActiveWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @Query private var exercisesCatalog: [ExerciseRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var sessionHistory: [WorkoutSessionRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var swapTargetIndex: Int?
    @State private var showAddExerciseSheet = false
    @State private var showReorderSheet = false
    @State private var showFinishSheet = false
    @State private var showDiscardAlert = false
    @State private var subjectiveRPE: Double = 7.5
    @State private var finishNotes: String = ""
    @State private var selectedInfoExercise: ExerciseRecord?

    private var profile: UserProfile? { profiles.first }
    private var settings: UserSettingsRecord? { settingsList.first }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topStatusHeader

                if workoutManager.restTimer.isRunning {
                    restTimerBar
                }

                ScrollView {
                    LazyVStack(spacing: 14) {
                        if workoutManager.exercises.isEmpty {
                            EmptyStateCard(
                                title: "Пока нет упражнений",
                                message: "Добавьте первое упражнение из библиотеки, чтобы начать запись подходов.",
                                systemImage: "dumbbell.fill",
                                actionTitle: "Добавить упражнение"
                            ) {
                                showAddExerciseSheet = true
                            }
                        } else {
                            ForEach(Array(workoutManager.exercises.enumerated()), id: \.element.id) { index, ex in
                                exerciseCard(index: index, exercise: ex)
                            }
                        }

                        AtletSecondaryButton(title: "Добавить упражнение", systemImage: "plus.circle.fill") {
                            showAddExerciseSheet = true
                        }
                        .padding(.top, 4)

                        AtletCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Заметки к тренировке")
                                    .font(.subheadline.weight(.semibold))
                                TextField("Самочувствие, сон, заметки по весам...", text: Bindable(workoutManager).notes, axis: .vertical)
                                    .lineLimit(2...4)
                                    .onChange(of: workoutManager.notes) { _, _ in
                                        workoutManager.persistDraftImmediately()
                                    }
                            }
                        }
                    }
                    .padding(AtletMetrics.screenPadding)
                }
                .background(Color.atletBackground)
            }
            .navigationTitle(workoutManager.dayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        workoutManager.isPresentingWorkoutScreen = false
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.headline)
                    }
                    .accessibilityLabel("Свернуть экран тренировки")
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            workoutManager.togglePause()
                        } label: {
                            Label(workoutManager.isPaused ? "Возобновить" : "Пауза", systemImage: workoutManager.isPaused ? "play.fill" : "pause.fill")
                        }
                        Button {
                            showReorderSheet = true
                        } label: {
                            Label("Изменить порядок", systemImage: "arrow.up.arrow.down")
                        }
                        Button(role: .destructive) {
                            showDiscardAlert = true
                        } label: {
                            Label("Отменить тренировку", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }

                    Button("Завершить") {
                        finishNotes = workoutManager.notes
                        showFinishSheet = true
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.atletSuccess)
                }
            }
            .sheet(item: Binding(
                get: { swapTargetIndex.map { SwapSheetIndex(index: $0) } },
                set: { swapTargetIndex = $0?.index }
            )) { item in
                if workoutManager.exercises.indices.contains(item.index) {
                    SmartExerciseSwapSheet(
                        currentExerciseKey: workoutManager.exercises[item.index].exerciseKey,
                        catalog: exercisesCatalog,
                        profile: profile
                    ) { replacement, resetWeight in
                        workoutManager.replaceExercise(
                            at: item.index,
                            with: replacement,
                            resetWeights: resetWeight,
                            history: sessionHistory
                        )
                    }
                }
            }
            .sheet(isPresented: $showAddExerciseSheet) {
                ExercisePickerSheet(catalog: exercisesCatalog) { selected in
                    workoutManager.addExercise(selected, history: sessionHistory)
                }
            }
            .sheet(isPresented: $showReorderSheet) {
                ReorderExercisesSheet()
            }
            .sheet(item: $selectedInfoExercise) { ex in
                NavigationStack {
                    ExerciseDetailView(exercise: ex)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Закрыть") { selectedInfoExercise = nil }
                            }
                        }
                }
            }
            .sheet(isPresented: $showFinishSheet) {
                finishWorkoutSheet
            }
            .alert("Отменить тренировку?", isPresented: $showDiscardAlert) {
                Button("Продолжить тренировку", role: .cancel) {}
                Button("Удалить черновик", role: .destructive) {
                    workoutManager.discardActiveWorkout()
                }
            } message: {
                Text("Несохранённые подходы текущей сессии будут удалены.")
            }
        }
    }

    private var topStatusHeader: some View {
        VStack(spacing: 8) {
            HStack {
                Label(workoutManager.formattedElapsed, systemImage: workoutManager.isPaused ? "pause.circle.fill" : "timer")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(workoutManager.isPaused ? Color.atletWarning : Color.atletTextPrimary)

                Spacer()

                Text("Упражнений: \(workoutManager.completedExercisesCount)/\(workoutManager.exercises.count)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.atletTextSecondary)
            }

            ProgressView(value: workoutManager.overallProgressFraction)
                .tint(Color.atletSuccess)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.atletSurface)
    }

    private var restTimerBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "hourglass")
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 1) {
                Text("Отдых")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.85))
                Text(workoutManager.restTimer.formattedRemaining)
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.white)
            }
            Spacer()
            Button("-15с") {
                workoutManager.restTimer.adjust(by: -15)
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(0.2))
            .foregroundStyle(.white)
            .clipShape(Capsule())

            Button("+15с") {
                workoutManager.restTimer.adjust(by: 15)
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(0.2))
            .foregroundStyle(.white)
            .clipShape(Capsule())

            Button("Сброс") {
                workoutManager.restTimer.stop()
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white)
            .foregroundStyle(Color.atletAccent)
            .clipShape(Capsule())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.atletAccent)
    }

    @ViewBuilder
    private func exerciseCard(index: Int, exercise: PerformedExercise) -> some View {
        let catalogEx = exercisesCatalog.first { $0.key == exercise.exerciseKey }
        let stepKg = catalogEx?.minWeightIncrementKg ?? exercise.equipment.defaultIncrementKg
        let progression = ProgressionAnalyzer.analyze(
            exerciseKey: exercise.exerciseKey,
            targetRepMin: exercise.targetRepMin,
            targetRepMax: exercise.targetRepMax,
            targetWorkingSets: max(1, exercise.sets.filter { $0.setType != .warmup }.count),
            minWeightStepKg: stepKg,
            recentSessions: sessionHistory,
            isMinor: profile?.isMinor ?? false,
            progressionMode: settings?.progressionMode ?? .doubleProgression,
            customStepKg: settings?.customWeightStepKg ?? 2.5
        )

        AtletCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            if let group = exercise.supersetGroup {
                                Text("Суперсет \(group)")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.atletInfo.opacity(0.15))
                                    .foregroundStyle(Color.atletInfo)
                                    .clipShape(Capsule())
                            }
                            Text(exercise.primaryMuscle.shortName)
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                            Text("•")
                                .foregroundStyle(Color.atletTextSecondary)
                            Text("\(exercise.targetRepMin)–\(exercise.targetRepMax) повт. • отдых \(exercise.restSeconds)с")
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                        }

                        Text(exercise.exerciseName)
                            .font(.headline)
                            .foregroundStyle(exercise.isSkipped ? Color.atletTextSecondary : Color.atletTextPrimary)
                            .strikethrough(exercise.isSkipped)
                    }

                    Spacer()

                    Menu {
                        if let catalogEx {
                            Button {
                                selectedInfoExercise = catalogEx
                            } label: {
                                Label("Техника и история", systemImage: "info.circle")
                            }
                        }
                        Button {
                            swapTargetIndex = index
                        } label: {
                            Label("Заменить упражнение", systemImage: "arrow.triangle.2.circlepath")
                        }
                        Button {
                            workoutManager.addSet(toExerciseAt: index, setType: .warmup)
                        } label: {
                            Label("Добавить разминочный подход", systemImage: "flame")
                        }
                        Button {
                            workoutManager.toggleSkipExercise(at: index)
                        } label: {
                            Label(exercise.isSkipped ? "Вернуть упражнение" : "Пропустить упражнение", systemImage: "forward.end")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.atletTextSecondary)
                    }
                }

                if !exercise.isSkipped {
                    progressionHintBanner(progression: progression, exerciseIndex: index)

                    // Set table header matching Section 9 spec
                    HStack(spacing: 6) {
                        Text("№")
                            .frame(width: 28, alignment: .leading)
                        Text("Прошлый")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("Вес (кг)")
                            .frame(width: 72, alignment: .center)
                        Text("Повт.")
                            .frame(width: 58, alignment: .center)
                        Text("Готово")
                            .frame(width: 48, alignment: .center)
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.atletTextSecondary)

                    ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { setIdx, setItem in
                        setRow(exerciseIndex: index, setIndex: setIdx, set: setItem)
                    }

                    HStack(spacing: 10) {
                        Button {
                            workoutManager.addSet(toExerciseAt: index, setType: .working)
                        } label: {
                            Label("Подход", systemImage: "plus")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.atletSecondarySurface)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        if exercise.sets.count > 1 {
                            Button {
                                workoutManager.removeSet(exerciseIndex: index, setIndex: exercise.sets.count - 1)
                            } label: {
                                Label("Убрать", systemImage: "minus")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.atletSecondarySurface)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer()

                        Button {
                            swapTargetIndex = index
                        } label: {
                            Label("Замена", systemImage: "arrow.triangle.2.circlepath")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.atletAccent)
                        }
                        .buttonStyle(.plain)
                    }

                    TextField(
                        "Заметка к упражнению...",
                        text: Binding(
                            get: { workoutManager.exercises.indices.contains(index) ? workoutManager.exercises[index].notes : "" },
                            set: { workoutManager.updateExerciseNotes(at: index, notes: $0) }
                        )
                    )
                    .font(.caption)
                    .padding(8)
                    .background(Color.atletSecondarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    @ViewBuilder
    private func progressionHintBanner(progression: ProgressionRecommendation, exerciseIndex: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.atletInfo)
                Text(progression.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.atletTextPrimary)
            }
            Text(progression.explanation)
                .font(.caption2)
                .foregroundStyle(Color.atletTextSecondary)

            if progression.requiresUserConfirmation {
                switch progression.action {
                case .increaseWeight(let newWeight, _), .deloadOrReduce(let newWeight):
                    Button("Применить \(ProgressionAnalyzer.formatWeight(newWeight)) кг") {
                        workoutManager.applyRecommendedWeight(newWeight, toExerciseAt: exerciseIndex)
                        HapticManager.shared.selection()
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.atletInfo.opacity(0.15))
                    .foregroundStyle(Color.atletInfo)
                    .clipShape(Capsule())
                default:
                    EmptyView()
                }
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.atletInfo.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func setRow(exerciseIndex: Int, setIndex: Int, set: PerformedSet) -> some View {
        HStack(spacing: 6) {
            Button {
                let nextType: SetType = set.setType == .working ? .warmup : (set.setType == .warmup ? .dropSet : .working)
                workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, setType: nextType)
            } label: {
                Text(set.setType == .working ? "\(set.setNumber)" : set.setType.shortBadge)
                    .font(.caption.weight(.bold).monospacedDigit())
                    .frame(width: 28, height: 34)
                    .background(set.setType == .warmup ? Color.atletWarning.opacity(0.18) : Color.atletSecondarySurface)
                    .foregroundStyle(set.setType == .warmup ? Color.atletWarning : Color.atletTextPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)

            Text(set.previousSummary ?? "—")
                .font(.caption2)
                .foregroundStyle(Color.atletTextSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            TextField(
                "0",
                value: Binding(
                    get: { workoutManager.exercises[exerciseIndex].sets[setIndex].weightKg },
                    set: { workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, weightKg: $0) }
                ),
                format: .number
            )
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.center)
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .frame(width: 72, height: 36)
            .background(Color.atletSecondarySurface)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            TextField(
                "0",
                value: Binding(
                    get: { workoutManager.exercises[exerciseIndex].sets[setIndex].reps },
                    set: { workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, reps: $0) }
                ),
                format: .number
            )
            .keyboardType(.numberPad)
            .multilineTextAlignment(.center)
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .frame(width: 58, height: 36)
            .background(Color.atletSecondarySurface)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Button {
                workoutManager.toggleSetCompletion(exerciseIndex: exerciseIndex, setIndex: setIndex)
            } label: {
                Image(systemName: set.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.isCompleted ? Color.atletSuccess : Color.atletTextSecondary)
                    .frame(width: 48, height: 38)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(set.isCompleted ? "Подход выполнен" : "Отметить подход выполненным")
        }
        .padding(.vertical, 2)
        .background(set.isCompleted ? Color.atletSuccess.opacity(0.08) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var finishWorkoutSheet: some View {
        NavigationStack {
            Form {
                Section("Итог тренировки") {
                    LabeledContent("Длительность", value: workoutManager.formattedElapsed)
                    let tonnage = StrengthMetricsCalculator.sessionTonnage(exercises: workoutManager.exercises)
                    LabeledContent("Расчётный тоннаж", value: "\(Int(tonnage.rounded())) кг")
                    LabeledContent("Упражнений выполнено", value: "\(workoutManager.completedExercisesCount) из \(workoutManager.exercises.count)")
                }

                Section("Субъективная сложность (RPE)") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Оценка тяжести")
                            Spacer()
                            Text(String(format: "%.1f / 10", subjectiveRPE))
                                .fontWeight(.bold)
                                .foregroundStyle(Color.atletAccent)
                        }
                        Slider(value: $subjectiveRPE, in: 1...10, step: 0.5)
                    }
                }

                Section("Комментарий") {
                    TextField("Что удалось, что скорректировать в следующий раз...", text: $finishNotes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Завершение тренировки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Назад") { showFinishSheet = false }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Сохранить") {
                        _ = try? workoutManager.finishWorkout(
                            subjectiveRPE: subjectiveRPE,
                            sessionNotes: finishNotes,
                            context: modelContext
                        )
                        showFinishSheet = false
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }
}

private struct SwapSheetIndex: Identifiable {
    let index: Int
    var id: Int { index }
}

private struct ReorderExercisesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ActiveWorkoutManager.self) private var workoutManager

    var body: some View {
        NavigationStack {
            List {
                ForEach(workoutManager.exercises) { ex in
                    Text(ex.exerciseName)
                }
                .onMove { source, dest in
                    workoutManager.moveExercises(from: source, to: dest)
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Порядок упражнений")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}

struct SmartExerciseSwapSheet: View {
    @Environment(\.dismiss) private var dismiss
    let currentExerciseKey: String
    let catalog: [ExerciseRecord]
    let profile: UserProfile?
    let onSelect: (ExerciseRecord, Bool) -> Void

    @State private var strictEquipment = true
    @State private var searchText = ""

    private var currentExercise: ExerciseRecord? {
        catalog.first { $0.key == currentExerciseKey }
    }

    private var suggestions: [ExerciseSubstitutionSuggestion] {
        guard let currentExercise else { return [] }
        let equipmentSet = Set(profile?.availableEquipment ?? Equipment.allCases)
        let limitationsSet = Set(profile?.limitations ?? [])
        let all = ExerciseSubstitutionEngine.suggestAlternatives(
            for: currentExercise,
            catalog: catalog,
            availableEquipment: equipmentSet,
            limitations: limitationsSet,
            strictEquipmentFilter: strictEquipment,
            limit: 20
        )
        if searchText.isEmpty { return all }
        return all.filter { $0.exercise.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Учитывать доступное оборудование", isOn: $strictEquipment)
                    InlineBannerView(
                        kind: .info,
                        title: "Умная замена",
                        message: "При смене оборудования или биомеханики рабочий вес сбрасывается (или берётся из вашей истории этого упражнения), чтобы не рисковать техникой."
                    )
                }

                Section("Рекомендуемые замены") {
                    if suggestions.isEmpty {
                        Text("Подходящих замен с текущим фильтром не найдено. Попробуйте отключить фильтр оборудования.")
                            .font(.subheadline)
                            .foregroundStyle(Color.atletTextSecondary)
                    } else {
                        ForEach(suggestions) { item in
                            Button {
                                onSelect(item.exercise, item.shouldResetWeight)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(item.exercise.name)
                                            .font(.headline)
                                            .foregroundStyle(Color.atletTextPrimary)
                                        Spacer()
                                        Text("\(item.compatibilityScore)%")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(Color.atletSuccess)
                                    }
                                    Text("\(item.exercise.equipment.displayName) • \(item.reason)")
                                        .font(.caption)
                                        .foregroundStyle(Color.atletTextSecondary)
                                    Text(item.weightWarning)
                                        .font(.caption2)
                                        .foregroundStyle(Color.atletWarning)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Поиск альтернативы")
            .navigationTitle("Замена упражнения")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}

struct ExercisePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let catalog: [ExerciseRecord]
    let onPick: (ExerciseRecord) -> Void

    @State private var searchText = ""
    @State private var selectedMuscle: MuscleGroup?

    private var filtered: [ExerciseRecord] {
        catalog.filter { ex in
            let matchesMuscle = selectedMuscle == nil || ex.primaryMuscle == selectedMuscle
            let matchesText = searchText.isEmpty || ex.name.localizedCaseInsensitiveContains(searchText)
            return matchesMuscle && matchesText
        }
        .sorted { $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(title: "Все", isSelected: selectedMuscle == nil) {
                            selectedMuscle = nil
                        }
                        ForEach(MuscleGroup.allCases) { m in
                            FilterChip(title: m.shortName, isSelected: selectedMuscle == m) {
                                selectedMuscle = m
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }

                List(filtered) { ex in
                    Button {
                        onPick(ex)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(ex.name)
                                .font(.body.weight(.medium))
                                .foregroundStyle(Color.atletTextPrimary)
                            Text("\(ex.primaryMuscle.displayName) • \(ex.equipment.displayName)")
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                        }
                    }
                }
                .listStyle(.plain)
            }
            .searchable(text: $searchText, prompt: "Найти упражнение")
            .navigationTitle("Выбор упражнения")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}
