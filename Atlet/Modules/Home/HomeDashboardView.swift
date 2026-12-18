import SwiftData
import SwiftUI

struct HomeDashboardView: View {
    @Environment(ActiveWorkoutManager.self) private var workoutManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var profiles: [UserProfile]
    @Query private var programs: [WorkoutProgramRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var sessions: [WorkoutSessionRecord]
    @Query(sort: \PersonalRecordEntity.achievedAt, order: .reverse) private var personalRecords: [PersonalRecordEntity]
    @Query private var exercisesCatalog: [ExerciseRecord]
    @Query private var nutritionEntries: [NutritionEntryRecord]
    @Query private var savedMealPlans: [SavedMealPlanRecord]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var healthSummary: HealthActivitySummary?
    @State private var showAutoGenerator = false
    @State private var selectedWeeklyMuscle: MuscleGroup?

    private var profile: UserProfile { profiles.first ?? UserProfile() }
    private var activeProgram: WorkoutProgramRecord? { programs.first(where: \.isActive) }
    private var settings: UserSettingsRecord? { settingsList.first }
    private var todayKey: String { NutritionCalculator.dayKey() }

    private var nextWorkoutDay: PlannedWorkoutDay? {
        guard let prog = activeProgram, !prog.days.isEmpty else { return nil }
        let idx = sessions.count % prog.days.count
        return prog.days[idx]
    }

    private var workoutsThisWeek: Int {
        let weekStart = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return sessions.filter { $0.finishedAt >= weekStart }.count
    }

    private var weeklyTonnage: Double {
        let weekStart = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return sessions.filter { $0.finishedAt >= weekStart }.reduce(0.0) { $0 + $1.totalVolumeKg }
    }

    private var weeklySetsMap: [MuscleGroup: Double] {
        StrengthMetricsCalculator.weeklySetsByMuscleGroup(sessions: sessions)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AtletMetrics.sectionSpacing) {
                    greetingHeader

                    if workoutManager.hasActiveSession {
                        unfinishedWorkoutBanner
                    }

                    nextWorkoutHeroCard

                    weeklyCalendarStrip

                    // Weekly activity & PRs
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        MetricTile(
                            title: "За неделю",
                            value: "\(workoutsThisWeek) / \(activeProgram?.daysPerWeek ?? profile.trainingDaysPerWeek)",
                            subtitle: "Тоннаж: \(Int(weeklyTonnage.rounded())) кг",
                            systemImage: "flame.fill",
                            accent: .atletAccent
                        )
                        MetricTile(
                            title: "Последний рекорд",
                            value: personalRecords.first.map { "\(ProgressionAnalyzer.formatWeight($0.weightKg)) кг × \($0.reps)" } ?? "Пока нет",
                            subtitle: personalRecords.first?.exerciseName ?? "Зафиксируйте веса в зале",
                            systemImage: "trophy.fill",
                            accent: .atletWarning
                        )
                    }

                    nutritionSummaryCard

                    // Anatomical muscle load card
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("Нагрузка на мышцы (7 дн.)", systemImage: "figure.strengthtraining.functional")
                                    .font(.headline)
                                Spacer()
                                if let selectedWeeklyMuscle {
                                    Text("\(selectedWeeklyMuscle.shortName): \(String(format: "%.0f", weeklySetsMap[selectedWeeklyMuscle] ?? 0))")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Color.atletAccent)
                                }
                            }
                            AnatomicalMuscleMapView(
                                mode: .weeklyVolume(setsByMuscle: weeklySetsMap, selectedMuscle: $selectedWeeklyMuscle),
                                gender: profile.gender
                            )
                        }
                    }

                    recoveryCard

                    quickAccessSection
                }
                .padding(AtletMetrics.screenPadding)
            }
            .background(Color.atletBackground)
            .navigationTitle("Главная")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showAutoGenerator) {
                AutoGeneratorView()
            }
            .task {
                if settings?.healthKitEnabled == true {
                    healthSummary = await HealthServiceProvider.makeService().fetchRecentSummary()
                }
                updateWidgetSnapshot()
            }
        }
    }

    private var greetingHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(timeGreeting), \(profile.name)")
                    .font(.title2.weight(.bold))
                Text(profile.primaryGoal.displayName)
                    .font(.subheadline)
                    .foregroundStyle(Color.atletTextSecondary)
            }
            Spacer()
            NavigationLink {
                AIAssistantView()
            } label: {
                Label("ИИ-тренер", systemImage: "sparkles")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .foregroundStyle(Color.atletAccent)
                    .atletLiquidGlass(in: Capsule(), style: .tinted(.atletAccent), interactive: true)
            }
        }
    }

    private var unfinishedWorkoutBanner: some View {
        AtletCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "play.circle.fill")
                        .foregroundStyle(Color.atletSuccess)
                    Text("Незавершённая тренировка")
                        .font(.headline)
                    Spacer()
                    Text(workoutManager.formattedElapsed)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                }
                ProgressView(value: workoutManager.overallProgressFraction)
                    .tint(Color.atletSuccess)
                Text("\(workoutManager.dayName) • Выполнено \(Int((workoutManager.overallProgressFraction * 100).rounded()))%")
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)
                AtletPrimaryButton(title: "Вернуться к тренировке", systemImage: "arrow.forward.circle.fill", tint: .atletSuccess) {
                    workoutManager.isPresentingWorkoutScreen = true
                }
            }
        }
    }

    private var nextWorkoutHeroCard: some View {
        AtletCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if let prog = activeProgram, let nextDay = nextWorkoutDay {
                    let prescription = PeriodizationEngine.prescription(
                        for: prog.periodizationType,
                        week: prog.currentCycleWeek,
                        totalWeeks: prog.durationWeeks,
                        isMinor: profile.isMinor
                    )
                    let coverPath = SeedMediaCatalog.shared.programCover(for: prog)

                    ZStack(alignment: .bottomLeading) {
                        RetinaBundleImage(
                            relativePath: coverPath,
                            fallbackSymbol: "dumbbell.fill",
                            maxPixelSize: 820,
                            contentMode: .fill
                        )
                        .frame(height: 148)
                        .frame(maxWidth: .infinity)
                        .clipped()

                        LinearGradient(
                            colors: [.clear, Color.black.opacity(0.75)],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(prog.name)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white.opacity(0.92))
                                Spacer()
                                Text("Неделя \(prog.currentCycleWeek)/\(prog.durationWeeks)")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(.ultraThinMaterial)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                            Text(nextDay.name)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                            Text("\(prescription.phaseName) • \(nextDay.exercises.count) упражнений")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .padding(14)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        if !nextDay.exercises.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(nextDay.exercises.prefix(6)) { ex in
                                        let media = SeedMediaCatalog.shared.exerciseMedia(forKey: ex.exerciseKey)
                                        VStack(alignment: .leading, spacing: 4) {
                                            RetinaBundleImage(
                                                relativePath: media.start,
                                                fallbackSymbol: ex.equipment.systemImage,
                                                maxPixelSize: 220,
                                                contentMode: .fill
                                            )
                                            .frame(width: 78, height: 56)
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                            Text(ex.exerciseName)
                                                .font(.caption2.weight(.medium))
                                                .lineLimit(1)
                                                .frame(width: 78, alignment: .leading)
                                        }
                                    }
                                }
                            }
                        }

                        AtletPrimaryButton(title: "Начать тренировку", systemImage: "play.fill") {
                            workoutManager.startWorkout(
                                program: prog,
                                day: nextDay,
                                exerciseCatalog: exercisesCatalog,
                                history: sessions,
                                settings: settings
                            )
                        }
                    }
                    .padding(14)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Нет активной программы")
                            .font(.headline)
                        Text("Соберите персональный план автоматически или начните свободную тренировку.")
                            .font(.caption)
                            .foregroundStyle(Color.atletTextSecondary)
                        HStack(spacing: 10) {
                            AtletPrimaryButton(title: "Начать тренировку", systemImage: "play.fill") {
                                workoutManager.startQuickEmptyWorkout(settings: settings)
                            }
                            AtletSecondaryButton(title: "Авто-план", systemImage: "wand.and.stars") {
                                showAutoGenerator = true
                            }
                        }
                    }
                    .padding(14)
                }
            }
        }
    }

    private var weeklyCalendarStrip: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let days: [Date] = (-3...3).compactMap { cal.date(byAdding: .day, value: $0, to: today) }
        let completedDays = Set(sessions.map { cal.startOfDay(for: $0.finishedAt) })

        return AtletCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Календарь недели")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    NavigationLink("Вся история") {
                        WorkoutHistoryView()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.atletAccent)
                }

                HStack(spacing: 6) {
                    ForEach(days, id: \.self) { date in
                        let isToday = cal.isDate(date, inSameDayAs: today)
                        let didTrain = completedDays.contains(date)
                        let dayNum = cal.component(.day, from: date)
                        let weekdayIdx = cal.component(.weekday, from: date)
                        let shortLabel = ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"][max(0, min(6, weekdayIdx - 1))]

                        VStack(spacing: 4) {
                            Text(shortLabel)
                                .font(.caption2)
                                .foregroundStyle(isToday ? Color.atletAccent : Color.atletTextSecondary)
                            Text("\(dayNum)")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .frame(width: 32, height: 32)
                                .background(
                                    didTrain
                                    ? Color.atletSuccess
                                    : (isToday ? Color.atletAccent.opacity(0.16) : Color.atletSecondarySurface)
                                )
                                .foregroundStyle(didTrain ? .white : (isToday ? Color.atletAccent : Color.atletTextPrimary))
                                .clipShape(Circle())
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private var nutritionSummaryCard: some View {
        let todayEntries = nutritionEntries.filter { $0.dateDayKey == todayKey }
        let targets = NutritionCalculator.calculateTargets(for: profile, showCaloriesForAdult: settings?.showCaloriesForAdult ?? true)
        let loggedKcal = todayEntries.reduce(0.0) { $0 + $1.kcal }
        let loggedP = todayEntries.reduce(0.0) { $0 + $1.protein }
        let loggedF = todayEntries.reduce(0.0) { $0 + $1.fat }
        let loggedC = todayEntries.reduce(0.0) { $0 + $1.carbs }

        return AtletCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Питание сегодня", systemImage: "fork.knife")
                        .font(.headline)
                    Spacer()
                    NavigationLink("Дневник") {
                        FoodDiaryView()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.atletAccent)
                }

                if targets.isMinorSafeMode {
                    Text("Режим здорового роста (<18 лет): сбалансированные приёмы пищи без жёстких ограничений калорий.")
                        .font(.caption)
                        .foregroundStyle(Color.atletTextSecondary)
                    Text("Записей сегодня: \(todayEntries.count) • Белок: \(Int(loggedP.rounded())) г")
                        .font(.subheadline.weight(.semibold))
                } else {
                    HStack(spacing: 14) {
                        if let targetKcal = targets.targetKcal {
                            MacroProgressRingView(
                                progress: loggedKcal / max(1, targetKcal),
                                centerTitle: "\(Int(loggedKcal.rounded()))",
                                centerSubtitle: "из \(Int(targetKcal))",
                                tint: .atletAccent,
                                lineWidth: 9
                            )
                            .frame(width: 82, height: 82)
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Белки: \(Int(loggedP.rounded())) / \(Int(targets.proteinGrams ?? 0)) г")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Color.atletSuccess)
                            Text("Жиры: \(Int(loggedF.rounded())) / \(Int(targets.fatGrams ?? 0)) г")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Color.atletWarning)
                            Text("Углеводы: \(Int(loggedC.rounded())) / \(Int(targets.carbsGrams ?? 0)) г")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Color.atletInfo)
                        }
                        Spacer()
                    }
                }

                if let plan = savedMealPlans.first, let firstDay = plan.days.first, !firstDay.entries.isEmpty {
                    Divider()
                    Text("Запланировано: \(firstDay.entries.map(\.title).prefix(3).joined(separator: " • "))")
                        .font(.caption2)
                        .foregroundStyle(Color.atletTextSecondary)
                        .lineLimit(2)
                }
            }
        }
    }

    private var recoveryCard: some View {
        let lastSession = sessions.first
        let recoveryTip: String = {
            if let last = lastSession, Date().timeIntervalSince(last.finishedAt) < 16 * 3600 {
                return "Недавняя тренировка была менее 16 часов назад — сфокусируйтесь на сне (7–9 ч), воде и достаточном белке."
            }
            if workoutsThisWeek >= (activeProgram?.daysPerWeek ?? profile.trainingDaysPerWeek) {
                return "Недельный план тренировок выполнен! Отдайте приоритет отдыху или лёгкой прогулке."
            }
            return "Организм готов к качественной тренировочной сессии. Не забывайте о разминочных подходах."
        }()

        return AtletCard {
            VStack(alignment: .leading, spacing: 6) {
                Label("Восстановление и активность", systemImage: "heart.text.square.fill")
                    .font(.headline)
                    .foregroundStyle(Color.atletSuccess)
                Text(recoveryTip)
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)

                if let healthSummary, healthSummary.isAvailableOnThisBuild {
                    HStack(spacing: 12) {
                        if let steps = healthSummary.stepsToday {
                            Text("Шаги: \(steps)")
                        }
                        if let sleep = healthSummary.sleepHoursLastNight {
                            Text(String(format: "Сон: %.1f ч", sleep))
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.atletInfo)
                }
            }
        }
    }

    private var quickAccessSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeaderView(title: "Быстрый доступ")
            HStack(spacing: 10) {
                NavigationLink {
                    WorkoutHistoryView()
                } label: {
                    quickLinkPill("История", icon: "clock.arrow.circlepath")
                }
                .buttonStyle(.plain)

                NavigationLink {
                    ExerciseLibraryView()
                } label: {
                    quickLinkPill("Упражнения", icon: "dumbbell")
                }
                .buttonStyle(.plain)

                NavigationLink {
                    KnowledgeBaseView()
                } label: {
                    quickLinkPill("База знаний", icon: "book")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func quickLinkPill(_ title: String, icon: String) -> some View {
        AtletCard(padding: 11) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(Color.atletAccent)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.atletTextPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var timeGreeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Доброе утро"
        case 12..<18: return "Добрый день"
        default: return "Добрый вечер"
        }
    }

    private func updateWidgetSnapshot() {
        var snap = WidgetSnapshot()
        snap.updatedAt = Date()
        snap.activeProgramName = activeProgram?.name ?? "Свободный план"
        snap.nextWorkoutTitle = nextWorkoutDay?.name ?? "Свободная тренировка"
        snap.currentCycleWeek = activeProgram?.currentCycleWeek ?? 1
        snap.totalCycleWeeks = activeProgram?.durationWeeks ?? 8
        snap.workoutsThisWeek = workoutsThisWeek
        snap.plannedWorkoutsPerWeek = activeProgram?.daysPerWeek ?? profile.trainingDaysPerWeek
        if let pr = personalRecords.first {
            snap.latestPRTitle = pr.exerciseName
            snap.latestPRValue = "\(ProgressionAnalyzer.formatWeight(pr.weightKg)) кг × \(pr.reps)"
        }
        if let plan = savedMealPlans.first?.days.first {
            snap.plannedMealsSummary = plan.entries.map { "\($0.slot.displayName): \($0.title)" }
        }
        WidgetSnapshotStore.save(snap)
        LiveActivityManager.shared.reloadAllWidgets()
    }
}
