import SwiftData
import SwiftUI

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let profile: UserProfile

    @State private var name = ""
    @State private var age = 24
    @State private var gender: GenderOption = .notSpecified
    @State private var heightCm = 175.0
    @State private var weightKg = 75.0
    @State private var experience: ExperienceLevel = .beginner
    @State private var fitnessLevel: ExperienceLevel = .beginner
    @State private var goal: TrainingGoal = .generalFitness
    @State private var recovery: RecoveryLevel = .normal
    @State private var activity: ActivityLevel = .moderate
    @State private var daysPerWeek = 3
    @State private var sessionMinutes = 60
    @State private var preferredDays: Set<DayOfWeek> = []
    @State private var equipment: Set<Equipment> = []
    @State private var limitations: Set<InjuryLimitation> = []
    @State private var allergies: Set<Allergen> = []
    @State private var dietaryPrefs: Set<DietaryPreference> = []
    @State private var budgetTier: BudgetTier = .standard
    @State private var mealCount = 4

    var body: some View {
        Form {
            Section("Личные данные") {
                TextField("Имя", text: $name)
                Stepper("Возраст: \(age) лет", value: $age, in: 13...90)
                Picker("Пол", selection: $gender) {
                    ForEach(GenderOption.allCases) { g in
                        Text(g.displayName).tag(g)
                    }
                }
                Stepper("Рост: \(Int(heightCm)) см", value: $heightCm, in: 130...225)
                Stepper("Вес: \(Int(weightKg)) кг", value: $weightKg, in: 35...190)
            }

            Section("Тренировки и восстановление") {
                Picker("Опыт", selection: $experience) {
                    ForEach(ExperienceLevel.allCases) { e in Text(e.displayName).tag(e) }
                }
                Picker("Физ. подготовка", selection: $fitnessLevel) {
                    ForEach(ExperienceLevel.allCases) { e in Text(e.displayName).tag(e) }
                }
                Picker("Основная цель", selection: $goal) {
                    ForEach(TrainingGoal.availableGoals(forAge: age)) { g in Text(g.displayName).tag(g) }
                }
                Picker("Восстановление", selection: $recovery) {
                    ForEach(RecoveryLevel.allCases) { r in Text(r.displayName).tag(r) }
                }
                Stepper("Дней в неделю: \(daysPerWeek)", value: $daysPerWeek, in: 2...6)
                Stepper("Длительность: \(sessionMinutes) мин", value: $sessionMinutes, in: 30...120, step: 10)
            }

            Section("Предпочтительные дни") {
                ForEach(DayOfWeek.allCases) { day in
                    Toggle(day.fullName, isOn: Binding(
                        get: { preferredDays.contains(day) },
                        set: { if $0 { preferredDays.insert(day) } else { preferredDays.remove(day) } }
                    ))
                }
            }

            Section("Доступное оборудование") {
                ForEach(Equipment.allCases) { eq in
                    Toggle(eq.displayName, isOn: Binding(
                        get: { equipment.contains(eq) },
                        set: { if $0 { equipment.insert(eq) } else { equipment.remove(eq) } }
                    ))
                }
            }

            Section("Ограничения и травмы") {
                ForEach(InjuryLimitation.allCases) { lim in
                    Toggle(lim.displayName, isOn: Binding(
                        get: { limitations.contains(lim) },
                        set: { if $0 { limitations.insert(lim) } else { limitations.remove(lim) } }
                    ))
                }
            }

            Section("Питание и аллергии") {
                Picker("Бытовая активность", selection: $activity) {
                    ForEach(ActivityLevel.allCases) { a in Text(a.displayName).tag(a) }
                }
                Picker("Бюджет", selection: $budgetTier) {
                    ForEach(BudgetTier.allCases) { b in Text(b.displayName).tag(b) }
                }
                Stepper("Приёмов пищи в день: \(mealCount)", value: $mealCount, in: 3...6)

                ForEach(DietaryPreference.allCases) { pref in
                    Toggle(pref.displayName, isOn: Binding(
                        get: { dietaryPrefs.contains(pref) },
                        set: { if $0 { dietaryPrefs.insert(pref) } else { dietaryPrefs.remove(pref) } }
                    ))
                }
            }

            Section("Аллергены (исключаются из рациона)") {
                ForEach(Allergen.allCases) { al in
                    Toggle(al.displayName, isOn: Binding(
                        get: { allergies.contains(al) },
                        set: { if $0 { allergies.insert(al) } else { allergies.remove(al) } }
                    ))
                }
            }
        }
        .navigationTitle("Параметры профиля")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { load() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Сохранить") { save() }
                    .fontWeight(.bold)
            }
        }
    }

    private func load() {
        name = profile.name
        age = profile.age
        gender = profile.gender
        heightCm = profile.heightCm
        weightKg = profile.weightKg
        experience = profile.experienceLevel
        fitnessLevel = profile.fitnessLevel
        goal = profile.primaryGoal
        recovery = profile.recoveryLevel
        activity = profile.activityLevel
        daysPerWeek = profile.trainingDaysPerWeek
        sessionMinutes = profile.sessionDurationMinutes
        preferredDays = Set(profile.preferredDays)
        equipment = Set(profile.availableEquipment)
        limitations = Set(profile.limitations)
        allergies = Set(profile.allergies)
        dietaryPrefs = Set(profile.dietaryPreferences)
        budgetTier = profile.budgetTier
        mealCount = profile.mealCountPerDay
    }

    private func save() {
        profile.name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Атлет" : name
        profile.age = age
        profile.gender = gender
        profile.heightCm = heightCm
        profile.weightKg = weightKg
        profile.experienceLevel = experience
        profile.fitnessLevel = fitnessLevel
        profile.primaryGoal = (age < 18 && goal == .bodyRecomposition) ? .generalFitness : goal
        profile.recoveryLevel = recovery
        profile.activityLevel = activity
        profile.trainingDaysPerWeek = daysPerWeek
        profile.sessionDurationMinutes = sessionMinutes
        profile.preferredDays = Array(preferredDays)
        profile.availableEquipment = Array(equipment)
        profile.limitations = Array(limitations)
        profile.allergies = Array(allergies)
        profile.dietaryPreferences = Array(dietaryPrefs)
        profile.budgetTier = budgetTier
        profile.mealCountPerDay = mealCount
        profile.updatedAt = Date()
        try? modelContext.save()
        HapticManager.shared.success()
        dismiss()
    }
}
