import SwiftData
import SwiftUI

struct ActiveWorkoutView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @Query private var exercisesCatalog: [ExerciseRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var sessionHistory: [WorkoutSessionRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]
    @Query private var personalRecords: [PersonalRecordEntity]

    @State private var swapTargetIndex: Int?
    @State private var showAddExerciseSheet = false
    @State private var showReorderSheet = false
    @State private var showFinishSheet = false
    @State private var showDiscardAlert = false
    @State private var showMuscleMapForActive = false
    @State private var subjectiveRPE: Double = 7.5
    @State private var finishNotes: String = ""
    @State private var selectedInfoExercise: ExerciseRecord?
    @FocusState private var isInputFocused: Bool

    private var profile: UserProfile? { profiles.first }
    private var settings: UserSettingsRecord? { settingsList.first }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topStatusHeader

                if workoutManager.restTimer.isRunning {
                    restTimerBar
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }

                ScrollViewReader { proxy in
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
                                exerciseSwitcherRail(proxy: proxy)

                                ForEach(Array(workoutManager.exercises.enumerated()), id: \.element.id) { index, ex in
                                    exerciseCard(index: index, exercise: ex)
                                        .id(ex.id)
                                }

                                if workoutManager.exercises.indices.contains(workoutManager.currentExerciseIndex + 1) {
                                    nextExercisePreview(workoutManager.exercises[workoutManager.currentExerciseIndex + 1])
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
                                        .focused($isInputFocused)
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
            }
            .animation(AtletAnimation.spring(reduceMotion: reduceMotion), value: workoutManager.restTimer.isRunning)
            .navigationTitle(workoutManager.dayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") {
                        isInputFocused = false
                    }
                    .fontWeight(.semibold)
                }

                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        HapticManager.shared.selection()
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
                            HapticManager.shared.selection()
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
                        HapticManager.shared.primaryButton()
                        finishNotes = workoutManager.notes
                        showFinishSheet = true
                    }
                    .fontWeight(.bold)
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
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Color.atletTextSecondary)
            }

            ProgressView(value: workoutManager.overallProgressFraction)
                .tint(Color.atletSuccess)
                .animation(AtletAnimation.spring(reduceMotion: reduceMotion), value: workoutManager.overallProgressFraction)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.atletSurface)
    }

    private var restTimerBar: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(Color.atletAccent.opacity(0.20), lineWidth: 4)
                    .frame(width: 38, height: 38)
                Circle()
                    .trim(from: 0, to: workoutManager.restTimer.progressFraction)
                    .stroke(Color.atletAccent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 38, height: 38)
                    .rotationEffect(.degrees(-90))
                Image(systemName: "hourglass")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.atletAccent)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Таймер отдыха")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.atletTextSecondary)
                Text(workoutManager.restTimer.formattedRemaining)
                    .font(.headline.weight(.bold).monospacedDigit())
                    .foregroundStyle(Color.atletAccent)
            }

            Spacer()

            HStack(spacing: 6) {
                restAdjustButton("-15с") {
                    workoutManager.restTimer.adjust(by: -15)
                    HapticManager.shared.selection()
                }
                restAdjustButton("+15с") {
                    workoutManager.restTimer.adjust(by: 15)
                    HapticManager.shared.selection()
                }
                Button("Сброс") {
                    workoutManager.restTimer.stop()
                    HapticManager.shared.selection()
                }
                .font(.caption.weight(.bold))
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Color.atletAccent)
                .foregroundStyle(.white)
                .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .atletLiquidGlass(in: RoundedRectangle(cornerRadius: 18, style: .continuous), style: .tinted(.atletAccent), interactive: true)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }

    private func restAdjustButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.caption.weight(.bold).monospacedDigit())
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.atletAccent.opacity(0.14))
            .foregroundStyle(Color.atletAccent)
            .clipShape(Capsule())
    }

    private func exerciseSwitcherRail(proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(workoutManager.exercises.enumerated()), id: \.element.id) { idx, ex in
                    let isCurrent = idx == workoutManager.currentExerciseIndex
                    let workingSets = ex.sets.filter { $0.setType != .warmup }
                    let isDone = !workingSets.isEmpty && workingSets.allSatisfy(\.isCompleted)

                    Button {
                        HapticManager.shared.selection()
                        withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
                            workoutManager.currentExerciseIndex = idx
                            proxy.scrollTo(ex.id, anchor: .top)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: isDone ? "checkmark.circle.fill" : "\(idx + 1).circle")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(isDone ? Color.atletSuccess : (isCurrent ? .white : Color.atletAccent))
                            Text(ex.exerciseName)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .frame(maxWidth: 130, alignment: .leading)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .foregroundStyle(isCurrent ? .white : Color.atletTextPrimary)
                        .background(isCurrent ? Color.atletAccent : Color.atletSurface)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(isCurrent ? Color.clear : Color.atletBorder, lineWidth: 0.7))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private func exerciseCard(index: Int, exercise: PerformedExercise) -> some View {
        let catalogEx = exercisesCatalog.first { $0.key == exercise.exerciseKey }
        let stepKg = max(0.5, catalogEx?.minWeightIncrementKg ?? exercise.equipment.defaultIncrementKg)
        let isFocusedExercise = (index == workoutManager.currentExerciseIndex)
        let bestPR = personalRecords
            .filter { $0.exerciseKey == exercise.exerciseKey && $0.recordType == .maxWeight }
            .max(by: { $0.value < $1.value })

        let progression = ProgressionAnalyzer.analyze(
            exerciseKey: exercise.exerciseKey,
            targetRepMin: exercise.targetRepMin,
            targetRepMax: exercise.targetRepMax,
            targetWorkingSets: max(1, exercise.sets.filter { $0.setType != .warmup }.count),
            minWeightStepKg: catalogEx?.minWeightIncrementKg ?? exercise.equipment.defaultIncrementKg,
            recentSessions: sessionHistory,
            isMinor: profile?.isMinor ?? false,
            progressionMode: settings?.progressionMode ?? .doubleProgression,
            customStepKg: settings?.customWeightStepKg ?? 2.5
        )

        AtletCard {
            VStack(alignment: .leading, spacing: 12) {
                // Header
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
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
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.atletAccent)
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

                        if let bestPR {
                            Label("Личный рекорд: \(ProgressionAnalyzer.formatWeight(bestPR.weightKg)) кг × \(bestPR.reps)", systemImage: "trophy.fill")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Color.atletWarning)
                        }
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
                            withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
                                showMuscleMapForActive.toggle()
                            }
                        } label: {
                            Label("Карта работающих мышц", systemImage: "figure.stand")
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
                            .frame(width: 36, height: 36)
                    }
                }

                if !exercise.isSkipped {
                    if isFocusedExercise {
                        ExerciseVisualDemoView(
                            exerciseKey: exercise.exerciseKey,
                            equipmentFallbackIcon: exercise.equipment.systemImage,
                            height: 190
                        )

                        if showMuscleMapForActive {
                            AnatomicalMuscleMapView(
                                mode: .exerciseFocus(
                                    primary: exercise.primaryMuscle,
                                    secondary: exercise.secondaryMuscles
                                ),
                                gender: profile?.gender ?? .male
                            )
                            .padding(.top, 2)
                        }
                    } else {
                        Button {
                            HapticManager.shared.selection()
                            withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
                                workoutManager.currentExerciseIndex = index
                            }
                        } label: {
                            HStack(spacing: 10) {
                                let media = SeedMediaCatalog.shared.exerciseMedia(forKey: exercise.exerciseKey)
                                RetinaBundleImage(
                                    relativePath: media.start,
                                    fallbackSymbol: exercise.equipment.systemImage,
                                    maxPixelSize: 220,
                                    contentMode: .fill
                                )
                                .frame(width: 60, height: 48)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                Text("Открыть демонстрацию и мышцы")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.atletAccent)
                                Spacer()
                                Image(systemName: "chevron.down")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                            .padding(8)
                            .background(Color.atletSecondarySurface)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    progressionHintBanner(progression: progression, exerciseIndex: index)

                    // Set table header
                    HStack(spacing: 6) {
                        Text("№")
                            .frame(width: 26, alignment: .leading)
                        Text("Прошлый")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("Вес (кг)")
                            .frame(width: 106, alignment: .center)
                        Text("Повт.")
                            .frame(width: 82, alignment: .center)
                        Text("Ок")
                            .frame(width: 44, alignment: .center)
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.atletTextSecondary)

                    ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { setIdx, setItem in
                        setRow(exerciseIndex: index, setIndex: setIdx, set: setItem, stepKg: stepKg)
                    }

                    HStack(spacing: 10) {
                        Button {
                            workoutManager.addSet(toExerciseAt: index, setType: .working)
                            HapticManager.shared.selection()
                        } label: {
                            Label("Подход", systemImage: "plus")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.atletSecondarySurface)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        if exercise.sets.count > 1 {
                            Button {
                                workoutManager.removeSet(exerciseIndex: index, setIndex: exercise.sets.count - 1)
                                HapticManager.shared.selection()
                            } label: {
                                Label("Убрать", systemImage: "minus")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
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
                    .focused($isInputFocused)
                    .padding(9)
                    .background(Color.atletSecondarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: AtletMetrics.cardCornerRadius, style: .continuous)
                .strokeBorder(isFocusedExercise ? Color.atletAccent.opacity(0.35) : Color.clear, lineWidth: 1.5)
        )
    }

    private func nextExercisePreview(_ next: PerformedExercise) -> some View {
        AtletCard(padding: 12) {
            HStack(spacing: 12) {
                let media = SeedMediaCatalog.shared.exerciseMedia(forKey: next.exerciseKey)
                RetinaBundleImage(
                    relativePath: media.start,
                    fallbackSymbol: next.equipment.systemImage,
                    maxPixelSize: 220,
                    contentMode: .fill
                )
                .frame(width: 54, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Следующее упражнение")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.atletAccent)
                    Text(next.exerciseName)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text("\(next.sets.count) подх. • \(next.targetRepMin)–\(next.targetRepMax) повт.")
                        .font(.caption2)
                        .foregroundStyle(Color.atletTextSecondary)
                }
                Spacer()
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
                        HapticManager.shared.weightAdjusted()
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
    private func setRow(exerciseIndex: Int, setIndex: Int, set: PerformedSet, stepKg: Double) -> some View {
        HStack(spacing: 5) {
            Button {
                let nextType: SetType = set.setType == .working ? .warmup : (set.setType == .warmup ? .dropSet : .working)
                workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, setType: nextType)
                HapticManager.shared.selection()
            } label: {
                Text(set.setType == .working ? "\(set.setNumber)" : set.setType.shortBadge)
                    .font(.caption.weight(.bold).monospacedDigit())
                    .frame(width: 26, height: 36)
                    .background(set.setType == .warmup ? Color.atletWarning.opacity(0.18) : Color.atletSecondarySurface)
                    .foregroundStyle(set.setType == .warmup ? Color.atletWarning : Color.atletTextPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)

            Text(set.previousSummary ?? "—")
                .font(.caption2)
                .foregroundStyle(Color.atletTextSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Fast Weight Stepper + TextField
            HStack(spacing: 2) {
                Button {
                    let current = workoutManager.exercises[exerciseIndex].sets[setIndex].weightKg
                    workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, weightKg: max(0, current - stepKg))
                    HapticManager.shared.weightAdjusted()
                } label: {
                    Image(systemName: "minus")
                        .font(.caption2.weight(.bold))
                        .frame(width: 24, height: 36)
                        .foregroundStyle(Color.atletTextSecondary)
                }
                .buttonStyle(.plain)

                TextField(
                    "0",
                    value: Binding(
                        get: { workoutManager.exercises[exerciseIndex].sets[setIndex].weightKg },
                        set: { workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, weightKg: $0) }
                    ),
                    format: .number
                )
                .keyboardType(.decimalPad)
                .focused($isInputFocused)
                .multilineTextAlignment(.center)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .frame(width: 52, height: 36)

                Button {
                    let current = workoutManager.exercises[exerciseIndex].sets[setIndex].weightKg
                    workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, weightKg: current + stepKg)
                    HapticManager.shared.weightAdjusted()
                } label: {
                    Image(systemName: "plus")
                        .font(.caption2.weight(.bold))
                        .frame(width: 24, height: 36)
                        .foregroundStyle(Color.atletAccent)
                }
                .buttonStyle(.plain)
            }
            .background(Color.atletSecondarySurface)
            .clipShape(RoundedRectangle(cornerRadius: 9))

            // Fast Reps Stepper + TextField
            HStack(spacing: 1) {
                Button {
                    let current = workoutManager.exercises[exerciseIndex].sets[setIndex].reps
                    workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, reps: max(1, current - 1))
                    HapticManager.shared.weightAdjusted()
                } label: {
                    Image(systemName: "minus")
                        .font(.caption2.weight(.bold))
                        .frame(width: 20, height: 36)
                        .foregroundStyle(Color.atletTextSecondary)
                }
                .buttonStyle(.plain)

                TextField(
                    "0",
                    value: Binding(
                        get: { workoutManager.exercises[exerciseIndex].sets[setIndex].reps },
                        set: { workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, reps: $0) }
                    ),
                    format: .number
                )
                .keyboardType(.numberPad)
                .focused($isInputFocused)
                .multilineTextAlignment(.center)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .frame(width: 38, height: 36)

                Button {
                    let current = workoutManager.exercises[exerciseIndex].sets[setIndex].reps
                    workoutManager.updateSet(exerciseIndex: exerciseIndex, setIndex: setIndex, reps: current + 1)
                    HapticManager.shared.weightAdjusted()
                } label: {
                    Image(systemName: "plus")
                        .font(.caption2.weight(.bold))
                        .frame(width: 20, height: 36)
                        .foregroundStyle(Color.atletAccent)
                }
                .buttonStyle(.plain)
            }
            .background(Color.atletSecondarySurface)
            .clipShape(RoundedRectangle(cornerRadius: 9))

            Button {
                isInputFocused = false
                withAnimation(AtletAnimation.snappy(reduceMotion: reduceMotion)) {
                    workoutManager.toggleSetCompletion(exerciseIndex: exerciseIndex, setIndex: setIndex)
                }
            } label: {
                Image(systemName: set.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.isCompleted ? Color.atletSuccess : Color.atletTextSecondary)
                    .frame(width: 44, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(set.isCompleted ? "Подход выполнен" : "Отметить подход выполненным")
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 2)
        .background(set.isCompleted ? Color.atletSuccess.opacity(0.09) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 10))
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
                                HStack(spacing: 10) {
                                    let media = SeedMediaCatalog.shared.exerciseMedia(forKey: item.exercise.key)
                                    RetinaBundleImage(
                                        relativePath: media.start,
                                        fallbackSymbol: item.exercise.equipment.systemImage,
                                        maxPixelSize: 200,
                                        contentMode: .fill
                                    )
                                    .frame(width: 52, height: 42)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))

                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(item.exercise.name)
                                                .font(.subheadline.weight(.semibold))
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
                                }
                                .padding(.vertical, 3)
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
                        HStack(spacing: 10) {
                            let media = SeedMediaCatalog.shared.exerciseMedia(forKey: ex.key)
                            RetinaBundleImage(
                                relativePath: media.start,
                                fallbackSymbol: ex.equipment.systemImage,
                                maxPixelSize: 200,
                                contentMode: .fill
                            )
                            .frame(width: 52, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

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
