import SwiftData
import SwiftUI

struct HomeDashboardView: View {
    @Environment(ActiveWorkoutManager.self) private var workoutManager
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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AtletMetrics.sectionSpacing) {
                    greetingHeader

                    if workoutManager.hasActiveSession {
                        unfinishedWorkoutBanner
                    }

                    nextWorkoutCard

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
                Label("ИИ", systemImage: "sparkles")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.atletAccent.opacity(0.14))
                    .foregroundStyle(Color.atletAccent)
                    .clipShape(Capsule())
            }
        }
    }

    private var unfinishedWorkoutBanner: some View {
        AtletCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "play.circle.fill")
                        .foregroundStyle(Color.atletSuccess)
                    Text("Незавершённая тренировка")
                        .font(.headline)
                    Spacer()
                    Text(workoutManager.formattedElapsed)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                }
                Text("\(workoutManager.dayName) • Прогресс: \(Int((workoutManager.overallProgressFraction * 100).rounded()))%")
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)
                AtletPrimaryButton(title: "Вернуться к тренировке", systemImage: "arrow.forward.circle.fill", tint: .atletSuccess) {
                    workoutManager.isPresentingWorkoutScreen = true
                }
            }
        }
    }

    private var nextWorkoutCard: some View {
        AtletCard {
            VStack(alignment: .leading, spacing: 10) {
                if let prog = activeProgram, let nextDay = nextWorkoutDay {
                    let prescription = PeriodizationEngine.prescription(
                        for: prog.periodizationType,
                        week: prog.currentCycleWeek,
                        totalWeeks: prog.durationWeeks,
                        isMinor: profile.isMinor
                    )
                    HStack {
                        Text(prog.name)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.atletAccent)
                        Spacer()
                        Text("Неделя \(prog.currentCycleWeek)/\(prog.durationWeeks)")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.atletSecondarySurface)
                            .clipShape(Capsule())
                    }

                    Text(nextDay.name)
                        .font(.title3.weight(.bold))

                    Text("\(prescription.phaseName) • \(nextDay.exercises.count) упражнений")
                        .font(.caption)
                        .foregroundStyle(Color.atletTextSecondary)

                    AtletPrimaryButton(title: "Начать тренировку", systemImage: "play.fill") {
                        workoutManager.startWorkout(
                            program: prog,
                            day: nextDay,
                            exerciseCatalog: exercisesCatalog,
                            history: sessions,
                            settings: settings
                        )
                    }
                } else {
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
            }
        }
    }

    private var nutritionSummaryCard: some View {
        let todayEntries = nutritionEntries.filter { $0.dateDayKey == todayKey }
        let targets = NutritionCalculator.calculateTargets(for: profile, showCaloriesForAdult: settings?.showCaloriesForAdult ?? true)
        let loggedKcal = todayEntries.reduce(0.0) { $0 + $1.kcal }
        let loggedP = todayEntries.reduce(0.0) { $0 + $1.protein }

        return AtletCard {
            VStack(alignment: .leading, spacing: 8) {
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
                    if let targetKcal = targets.targetKcal {
                        Text("\(Int(loggedKcal.rounded())) / \(Int(targetKcal)) ккал • Белок: \(Int(loggedP.rounded())) / \(Int(targets.proteinGrams ?? 0)) г")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                        ProgressView(value: min(1.0, loggedKcal / max(1, targetKcal)))
                            .tint(Color.atletSuccess)
                    } else {
                        Text("Белок сегодня: \(Int(loggedP.rounded())) г")
                            .font(.subheadline.weight(.semibold))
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
        AtletCard(padding: 10) {
            VStack(spacing: 5) {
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
