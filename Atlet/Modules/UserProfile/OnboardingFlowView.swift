import SwiftData
import SwiftUI

struct OnboardingFlowView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var exercisesCatalog: [ExerciseRecord]
    @Query private var existingPrograms: [WorkoutProgramRecord]

    let onComplete: () -> Void

    @State private var step = 0
    @State private var name = ""
    @State private var age = 24
    @State private var gender: GenderOption = .notSpecified
    @State private var heightCm = 176.0
    @State private var weightKg = 74.0

    @State private var experience: ExperienceLevel = .beginner
    @State private var fitnessLevel: ExperienceLevel = .beginner
    @State private var goal: TrainingGoal = .hypertrophy

    @State private var daysPerWeek = 3
    @State private var preferredDays: Set<DayOfWeek> = [.mon, .wed, .fri]
    @State private var sessionMinutes = 60

    @State private var selectedEquipment: Set<Equipment> = [.barbell, .dumbbell, .machine, .cable, .bodyweight]
    @State private var benchWeightText = ""
    @State private var squatWeightText = ""
    @State private var rdlWeightText = ""
    @State private var limitations: Set<InjuryLimitation> = []

    @State private var previewProgram: WorkoutProgramRecord?

    private let totalSteps = 6

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ProgressView(value: Double(step + 1) / Double(totalSteps))
                    .tint(Color.atletAccent)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        switch step {
                        case 0: welcomeAndBasicsStep
                        case 1: experienceAndGoalStep
                        case 2: scheduleStep
                        case 3: equipmentAndLiftsStep
                        case 4: limitationsStep
                        default: generatedProgramStep
                        }
                    }
                    .padding(20)
                }
                .background(Color.atletBackground)

                bottomNavigationBar
            }
            .navigationTitle("Настройка «Атлет»")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Steps

    private var welcomeAndBasicsStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Добро пожаловать в «Атлет»")
                .font(.title2.weight(.bold))
            Text("Настроим персональный тренировочный план и рекомендации по питанию. Все данные хранятся локально на вашем iPhone и доступны для изменения позже.")
                .font(.subheadline)
                .foregroundStyle(Color.atletTextSecondary)

            AtletCard {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("Ваше имя", text: $name)
                        .textFieldStyle(.roundedBorder)

                    Stepper("Возраст: \(age) лет", value: $age, in: 13...85)
                        .onChange(of: age) { _, newAge in
                            if newAge < 18 && goal == .bodyRecomposition {
                                goal = .generalFitness
                            }
                        }

                    if age < 18 {
                        InlineBannerView(
                            kind: .info,
                            title: "Безопасный режим (<18 лет)",
                            message: "Будут отключены ограничительные диеты, дефицит калорий и предельные одноповторные попытки."
                        )
                    }

                    Picker("Пол (опционально)", selection: $gender) {
                        ForEach(GenderOption.allCases) { g in
                            Text(g.displayName).tag(g)
                        }
                    }

                    Stepper("Рост: \(Int(heightCm)) см", value: $heightCm, in: 130...225, step: 1)
                    Stepper("Вес: \(Int(weightKg)) кг", value: $weightKg, in: 35...190, step: 1)
                }
            }
        }
    }

    private var experienceAndGoalStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Опыт и главная цель")
                .font(.title2.weight(.bold))

            AtletCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Опыт силовых тренировок")
                        .font(.headline)
                    ForEach(ExperienceLevel.allCases) { lvl in
                        Button {
                            experience = lvl
                            HapticManager.shared.selection()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lvl.displayName).font(.subheadline.weight(.semibold))
                                    Text(lvl.descriptionText).font(.caption2).foregroundStyle(Color.atletTextSecondary)
                                }
                                Spacer()
                                Image(systemName: experience == lvl ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(experience == lvl ? Color.atletAccent : Color.atletTextSecondary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }

                    Divider()

                    Picker("Общая физическая форма", selection: $fitnessLevel) {
                        ForEach(ExperienceLevel.allCases) { lvl in
                            Text(lvl.displayName).tag(lvl)
                        }
                    }
                }
            }

            AtletCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Основная тренировочная цель")
                        .font(.headline)
                    ForEach(TrainingGoal.availableGoals(forAge: age)) { item in
                        Button {
                            goal = item
                            HapticManager.shared.selection()
                        } label: {
                            HStack {
                                Text(item.displayName)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.atletTextPrimary)
                                Spacer()
                                Image(systemName: goal == item ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(goal == item ? Color.atletAccent : Color.atletTextSecondary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var scheduleStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("График тренировок")
                .font(.title2.weight(.bold))

            AtletCard {
                VStack(alignment: .leading, spacing: 14) {
                    Stepper("Тренировок в неделю: \(daysPerWeek)", value: $daysPerWeek, in: 2...6)
                    Stepper("Длительность занятия: \(sessionMinutes) мин", value: $sessionMinutes, in: 30...120, step: 10)

                    Divider()

                    Text("Предпочтительные дни")
                        .font(.headline)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                        ForEach(DayOfWeek.allCases) { d in
                            let selected = preferredDays.contains(d)
                            FilterChip(title: d.shortName, isSelected: selected) {
                                if selected {
                                    preferredDays.remove(d)
                                } else {
                                    preferredDays.insert(d)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var equipmentAndLiftsStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Инвентарь и рабочие веса")
                .font(.title2.weight(.bold))

            AtletCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Доступное оборудование")
                        .font(.headline)
                    ForEach(Equipment.allCases) { eq in
                        let isSelected = selectedEquipment.contains(eq)
                        Button {
                            if isSelected { selectedEquipment.remove(eq) }
                            else { selectedEquipment.insert(eq) }
                            HapticManager.shared.selection()
                        } label: {
                            HStack {
                                Label(eq.displayName, systemImage: eq.systemImage)
                                    .foregroundStyle(Color.atletTextPrimary)
                                Spacer()
                                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(isSelected ? Color.atletAccent : Color.atletTextSecondary)
                            }
                            .padding(.vertical, 3)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            AtletCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Текущие рабочие веса (опционально, кг)")
                        .font(.headline)
                    Text("Если укажете привычный вес на 6–10 повторений, программа предложит стартовые ориентиры.")
                        .font(.caption)
                        .foregroundStyle(Color.atletTextSecondary)

                    HStack {
                        Text("Жим лёжа")
                        Spacer()
                        TextField("напр. 60", text: $benchWeightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                            .textFieldStyle(.roundedBorder)
                    }
                    HStack {
                        Text("Приседания")
                        Spacer()
                        TextField("напр. 80", text: $squatWeightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                            .textFieldStyle(.roundedBorder)
                    }
                    HStack {
                        Text("Становая / Рум. тяга")
                        Spacer()
                        TextField("напр. 90", text: $rdlWeightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                            .textFieldStyle(.roundedBorder)
                    }
                }
            }
        }
    }

    private var limitationsStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Индивидуальные ограничения")
                .font(.title2.weight(.bold))
            Text("Отметьте зоны дискомфорта или перенесённые травмы, чтобы алгоритм исключил избыточную нагрузку на них.")
                .font(.subheadline)
                .foregroundStyle(Color.atletTextSecondary)

            AtletCard {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(InjuryLimitation.allCases) { lim in
                        let selected = limitations.contains(lim)
                        Button {
                            if selected { limitations.remove(lim) }
                            else { limitations.insert(lim) }
                            HapticManager.shared.selection()
                        } label: {
                            HStack {
                                Text(lim.displayName)
                                    .foregroundStyle(Color.atletTextPrimary)
                                Spacer()
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected ? Color.atletWarning : Color.atletTextSecondary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var generatedProgramStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ваша персональная программа готова")
                .font(.title2.weight(.bold))

            if let previewProgram {
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(previewProgram.name)
                            .font(.headline)
                            .foregroundStyle(Color.atletAccent)
                        Text(previewProgram.rationale)
                            .font(.subheadline)
                            .foregroundStyle(Color.atletTextSecondary)
                    }
                }

                ForEach(previewProgram.days) { day in
                    AtletCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(day.name)
                                .font(.headline)
                            ForEach(day.exercises) { ex in
                                Text("• \(ex.exerciseName) — \(ex.workingSets) × \(ex.repMin)–\(ex.repMax)")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private var bottomNavigationBar: some View {
        HStack(spacing: 12) {
            if step > 0 {
                AtletSecondaryButton(title: "Назад") {
                    withAnimation { step -= 1 }
                }
            }

            if step < totalSteps - 1 {
                AtletPrimaryButton(title: step == totalSteps - 2 ? "Составить план" : "Далее") {
                    if step == totalSteps - 2 {
                        buildPreview()
                    }
                    withAnimation { step += 1 }
                }
            } else {
                AtletPrimaryButton(title: "Начать тренировки", systemImage: "checkmark.circle.fill", tint: .atletSuccess) {
                    saveAndFinish()
                }
            }
        }
        .padding(16)
        .background(Color.atletSurface)
    }

    private func buildDraftProfile() -> UserProfile {
        let p = UserProfile()
        p.name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Атлет" : name.trimmingCharacters(in: .whitespacesAndNewlines)
        p.age = age
        p.gender = gender
        p.heightCm = heightCm
        p.weightKg = weightKg
        p.experienceLevel = experience
        p.fitnessLevel = fitnessLevel
        p.trainingDaysPerWeek = daysPerWeek
        p.preferredDays = preferredDays.isEmpty ? [.mon, .wed, .fri] : Array(preferredDays)
        p.sessionDurationMinutes = sessionMinutes
        p.availableEquipment = selectedEquipment.isEmpty ? [.bodyweight] : Array(selectedEquipment)
        p.limitations = Array(limitations)
        p.primaryGoal = goal

        var weights: [String: Double] = [:]
        if let b = Double(benchWeightText.replacingOccurrences(of: ",", with: ".")), b > 0 {
            weights["bench_press_barbell"] = b
        }
        if let s = Double(squatWeightText.replacingOccurrences(of: ",", with: ".")), s > 0 {
            weights["back_squat_barbell"] = s
        }
        if let r = Double(rdlWeightText.replacingOccurrences(of: ",", with: ".")), r > 0 {
            weights["conventional_deadlift"] = r
            weights["romanian_deadlift_barbell"] = (r * 0.8 / 2.5).rounded() * 2.5
        }
        p.currentWorkingWeights = weights
        p.hasCompletedOnboarding = true
        return p
    }

    private func buildPreview() {
        let draftProfile = buildDraftProfile()
        let req = ProgramGenerationRequest(profile: draftProfile)
        previewProgram = WorkoutProgramGenerator.generateProgram(request: req, catalog: exercisesCatalog)
    }

    private func saveAndFinish() {
        let existingProfiles = (try? modelContext.fetch(FetchDescriptor<UserProfile>())) ?? []
        for old in existingProfiles { modelContext.delete(old) }

        let finalProfile = buildDraftProfile()
        modelContext.insert(finalProfile)

        let measurement = BodyMeasurementRecord()
        measurement.date = Date()
        measurement.weightKg = finalProfile.weightKg
        modelContext.insert(measurement)

        if let prog = previewProgram {
            for p in existingPrograms { p.isActive = false }
            prog.isActive = true
            modelContext.insert(prog)
        }

        try? modelContext.save()
        HapticManager.shared.success()
        onComplete()
    }
}
