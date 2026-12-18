import SwiftData
import SwiftUI

struct FoodDiaryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \NutritionEntryRecord.loggedAt) private var allEntries: [NutritionEntryRecord]
    @Query private var waterRecords: [WaterIntakeRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var selectedDate: Date = Date()
    @State private var addingToSlot: MealSlot?
    @State private var scanningForSlot: MealSlot?

    private var profile: UserProfile { profiles.first ?? UserProfile() }
    private var dayKey: String { NutritionCalculator.dayKey(for: selectedDate) }
    private var dayEntries: [NutritionEntryRecord] { allEntries.filter { $0.dateDayKey == dayKey } }

    private var showCalories: Bool {
        !profile.isMinor && (settingsList.first?.showCaloriesForAdult ?? true)
    }

    private var targets: NutritionTargets {
        NutritionCalculator.calculateTargets(for: profile, showCaloriesForAdult: showCalories)
    }

    private var todayWaterRecord: WaterIntakeRecord? {
        waterRecords.first { $0.dateDayKey == dayKey }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                DatePicker("Дата дневника", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.atletSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                summaryCard

                waterCard

                ForEach(MealSlot.allCases) { slot in
                    mealSlotCard(slot)
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle("Дневник питания")
        .sheet(item: $addingToSlot) { slot in
            AddFoodEntryView(mealSlot: slot, dayKey: dayKey)
        }
        .sheet(item: $scanningForSlot) { slot in
            FoodCameraAnalyzerView(mealSlot: slot, dayKey: dayKey)
        }
    }

    private var summaryCard: some View {
        let totalKcal = dayEntries.reduce(0.0) { $0 + $1.kcal }
        let totalP = dayEntries.reduce(0.0) { $0 + $1.protein }
        let totalF = dayEntries.reduce(0.0) { $0 + $1.fat }
        let totalC = dayEntries.reduce(0.0) { $0 + $1.carbs }
        let totalFiber = dayEntries.reduce(0.0) { $0 + $1.fiber }

        return AtletCard {
            VStack(alignment: .leading, spacing: 10) {
                if targets.isMinorSafeMode {
                    InlineBannerView(
                        kind: .info,
                        title: targets.headlineNote,
                        message: targets.detailedGuidance
                    )
                    HStack {
                        Text("Белки: \(Int(totalP.rounded())) г")
                        Spacer()
                        Text("Жиры: \(Int(totalF.rounded())) г")
                        Spacer()
                        Text("Углеводы: \(Int(totalC.rounded())) г")
                    }
                    .font(.caption.weight(.semibold))
                    Text("Клетчатка: \(Int(totalFiber.rounded())) / \(Int(targets.fiberGrams)) г")
                        .font(.caption)
                        .foregroundStyle(Color.atletTextSecondary)
                } else {
                    HStack {
                        Text("Итоги за день")
                            .font(.headline)
                        Spacer()
                        if let kcalGoal = targets.targetKcal {
                            Text("\(Int(totalKcal.rounded())) / \(Int(kcalGoal)) ккал")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(Color.atletAccent)
                        }
                    }

                    if let pGoal = targets.proteinGrams, let fGoal = targets.fatGrams, let cGoal = targets.carbsGrams {
                        macroBar("Белки", current: totalP, target: pGoal, color: .atletSuccess)
                        macroBar("Жиры", current: totalF, target: fGoal, color: .atletWarning)
                        macroBar("Углеводы", current: totalC, target: cGoal, color: .atletInfo)
                    }
                    macroBar("Клетчатка", current: totalFiber, target: targets.fiberGrams, color: .atletAccent)
                }
            }
        }
    }

    private func macroBar(_ title: String, current: Double, target: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title)
                    .font(.caption.weight(.medium))
                Spacer()
                Text("\(Int(current.rounded())) / \(Int(target.rounded())) г")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.atletTextSecondary)
            }
            ProgressView(value: min(1.0, current / max(1, target)))
                .tint(color)
        }
    }

    private var waterCard: some View {
        let ml = todayWaterRecord?.milliliters ?? 0
        return AtletCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Вода", systemImage: "drop.fill")
                        .font(.headline)
                        .foregroundStyle(Color.atletInfo)
                    Spacer()
                    Text("\(ml) / \(targets.waterMilliliters) мл")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                }
                ProgressView(value: min(1.0, Double(ml) / Double(max(1, targets.waterMilliliters))))
                    .tint(Color.atletInfo)
                HStack(spacing: 10) {
                    Button("+250 мл") { addWater(250) }
                        .buttonStyle(.bordered)
                    Button("+500 мл") { addWater(500) }
                        .buttonStyle(.bordered)
                    if ml >= 250 {
                        Button("-250 мл") { addWater(-250) }
                            .buttonStyle(.bordered)
                    }
                }
                .font(.caption)
            }
        }
    }

    @ViewBuilder
    private func mealSlotCard(_ slot: MealSlot) -> some View {
        let entries = dayEntries.filter { $0.mealSlot == slot }
        AtletCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(slot.displayName, systemImage: slot.systemImage)
                        .font(.headline)
                    Spacer()
                    Button {
                        copyPreviousDaySlot(slot)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.caption)
                    }
                    .accessibilityLabel("Копировать вчерашний приём пищи")

                    Button {
                        scanningForSlot = slot
                    } label: {
                        Image(systemName: "camera.viewfinder")
                            .font(.subheadline)
                            .foregroundStyle(Color.atletInfo)
                    }
                    .accessibilityLabel("Распознать блюдо по фото")

                    Button {
                        addingToSlot = slot
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.atletAccent)
                    }
                }

                if entries.isEmpty {
                    Text("Пока ничего не добавлено")
                        .font(.caption)
                        .foregroundStyle(Color.atletTextSecondary)
                } else {
                    ForEach(entries) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.itemName)
                                    .font(.subheadline.weight(.medium))
                                Text("\(Int(entry.grams.rounded())) г • \(showCalories ? "\(Int(entry.kcal.rounded())) ккал • " : "")Б \(Int(entry.protein.rounded())) Ж \(Int(entry.fat.rounded())) У \(Int(entry.carbs.rounded()))")
                                    .font(.caption2)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                modelContext.delete(entry)
                                try? modelContext.save()
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func addWater(_ delta: Int) {
        if let record = todayWaterRecord {
            record.milliliters = max(0, record.milliliters + delta)
            record.updatedAt = Date()
        } else if delta > 0 {
            let record = WaterIntakeRecord()
            record.dateDayKey = dayKey
            record.milliliters = delta
            modelContext.insert(record)
        }
        try? modelContext.save()
        HapticManager.shared.selection()
    }

    private func copyPreviousDaySlot(_ slot: MealSlot) {
        guard let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: selectedDate) else { return }
        let prevKey = NutritionCalculator.dayKey(for: yesterday)
        let prevEntries = allEntries.filter { $0.dateDayKey == prevKey && $0.mealSlot == slot }
        guard !prevEntries.isEmpty else { return }
        for prev in prevEntries {
            let copy = NutritionEntryRecord()
            copy.dateDayKey = dayKey
            copy.loggedAt = Date()
            copy.mealSlot = slot
            copy.itemName = prev.itemName
            copy.foodKey = prev.foodKey
            copy.recipeKey = prev.recipeKey
            copy.grams = prev.grams
            copy.servings = prev.servings
            copy.kcal = prev.kcal
            copy.protein = prev.protein
            copy.fat = prev.fat
            copy.carbs = prev.carbs
            copy.fiber = prev.fiber
            modelContext.insert(copy)
        }
        try? modelContext.save()
        HapticManager.shared.success()
    }
}
