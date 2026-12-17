import SwiftData
import SwiftUI

struct MealPlannerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @Query private var recipes: [RecipeRecord]
    @Query(sort: \SavedMealPlanRecord.createdAt, order: .reverse) private var savedPlans: [SavedMealPlanRecord]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var isWeekly = false
    @State private var maxPrepTime = 45
    @State private var leftoversText = ""
    @State private var generatedDays: [MealPlanDay] = []
    @State private var statusBanner: String?

    private var profile: UserProfile { profiles.first ?? UserProfile() }
    private var showCalories: Bool { !profile.isMinor && (settingsList.first?.showCaloriesForAdult ?? true) }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                if profile.isMinor {
                    InlineBannerView(
                        kind: .info,
                        title: "Безопасный рацион (<18 лет)",
                        message: "План подбирает разнообразные полноценные блюда для роста и энергии без ограничения калорий и программ похудения."
                    )
                }

                AtletCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Формат", selection: $isWeekly) {
                            Text("На день").tag(false)
                            Text("На неделю").tag(true)
                        }
                        .pickerStyle(.segmented)

                        Stepper("Время готовки до \(maxPrepTime) мин", value: $maxPrepTime, in: 10...90, step: 5)

                        TextField("Продукты в холодильнике (через запятую)", text: $leftoversText)
                            .textFieldStyle(.roundedBorder)

                        AtletPrimaryButton(title: "Составить рацион", systemImage: "wand.and.stars") {
                            generatePlan()
                        }
                    }
                }

                if let statusBanner {
                    InlineBannerView(kind: .success, title: "Готово", message: statusBanner)
                }

                if !generatedDays.isEmpty {
                    HStack(spacing: 10) {
                        AtletSecondaryButton(title: "Сохранить рацион", systemImage: "bookmark.fill") {
                            savePlan()
                        }
                        AtletSecondaryButton(title: "В список покупок", systemImage: "cart.fill") {
                            pushToShoppingList()
                        }
                    }

                    ForEach(Array(generatedDays.enumerated()), id: \.element.id) { dayIdx, day in
                        AtletCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(day.dayTitle)
                                    .font(.headline)

                                ForEach(Array(day.entries.enumerated()), id: \.element.id) { entryIdx, entry in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(entry.slot.displayName)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(Color.atletAccent)
                                            Spacer()
                                            Button("Заменить") {
                                                swapMeal(dayIndex: dayIdx, entryIndex: entryIdx)
                                            }
                                            .font(.caption.weight(.semibold))
                                        }

                                        Text(entry.title)
                                            .font(.subheadline.weight(.semibold))

                                        HStack(spacing: 8) {
                                            Text("Порций: \(String(format: "%.1f", entry.servings))")
                                            if showCalories {
                                                Text("• \(Int(entry.kcal.rounded())) ккал")
                                            }
                                            Text("• Б \(Int(entry.protein.rounded())) Ж \(Int(entry.fat.rounded())) У \(Int(entry.carbs.rounded()))")
                                        }
                                        .font(.caption2)
                                        .foregroundStyle(Color.atletTextSecondary)
                                    }
                                    if entry.id != day.entries.last?.id {
                                        Divider()
                                    }
                                }
                            }
                        }
                    }
                }

                if !savedPlans.isEmpty {
                    SectionHeaderView(title: "Сохранённые рационы")
                    ForEach(savedPlans) { plan in
                        AtletCard(padding: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(plan.name)
                                        .font(.subheadline.weight(.semibold))
                                    Text("\(plan.days.count) дн. • \(plan.createdAt.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption2)
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                                Spacer()
                                Button("Открыть") {
                                    generatedDays = plan.days
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.atletAccent)
                            }
                        }
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle("План питания")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    ShoppingListView()
                } label: {
                    Image(systemName: "cart")
                }
            }
        }
    }

    private func generatePlan() {
        let prefs = leftoversText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        if isWeekly {
            generatedDays = MealPlanGenerator.generateWeeklyPlan(
                profile: profile,
                recipes: recipes,
                preferredIngredients: prefs,
                maxPrepTimeMinutes: maxPrepTime
            )
        } else {
            generatedDays = [
                MealPlanGenerator.generateDayPlan(
                    profile: profile,
                    recipes: recipes,
                    preferredIngredients: prefs,
                    maxPrepTimeMinutes: maxPrepTime,
                    dayTitle: "План на день"
                )
            ]
        }
        statusBanner = nil
        HapticManager.shared.success()
    }

    private func swapMeal(dayIndex: Int, entryIndex: Int) {
        guard generatedDays.indices.contains(dayIndex),
              generatedDays[dayIndex].entries.indices.contains(entryIndex) else { return }
        let current = generatedDays[dayIndex].entries[entryIndex]
        let filtered = MealPlanGenerator.filterRecipes(recipes: recipes, profile: profile, maxPrepTimeMinutes: maxPrepTime)
        let pool = filtered.isEmpty ? recipes : filtered
        let slotCategory: RecipeCategory
        switch current.slot {
        case .breakfast: slotCategory = .breakfast
        case .lunch: slotCategory = .lunch
        case .dinner: slotCategory = .dinner
        case .snack: slotCategory = .snack
        }
        let candidates = pool.filter { $0.key != current.recipeKey && $0.categories.contains(slotCategory) }
        guard let next = (candidates.isEmpty ? pool.filter { $0.key != current.recipeKey } : candidates).randomElement() else {
            return
        }

        let servings = profile.isMinor ? 1.0 : current.servings
        generatedDays[dayIndex].entries[entryIndex] = MealPlanEntryItem(
            slot: current.slot,
            recipeKey: next.key,
            title: next.name,
            servings: servings,
            kcal: (next.kcalPerServing * servings).rounded(),
            protein: (next.proteinPerServing * servings * 10).rounded() / 10,
            fat: (next.fatPerServing * servings * 10).rounded() / 10,
            carbs: (next.carbsPerServing * servings * 10).rounded() / 10,
            fiber: (next.fiberPerServing * servings * 10).rounded() / 10,
            prepTimeMinutes: next.prepTimeMinutes,
            ingredients: next.ingredients.map {
                RecipeIngredientItem(
                    foodId: $0.foodId,
                    foodName: $0.foodName,
                    grams: ($0.grams / Double(max(1, next.servings)) * servings).rounded()
                )
            }
        )
        HapticManager.shared.selection()
    }

    private func savePlan() {
        let plan = SavedMealPlanRecord()
        plan.name = isWeekly ? "Недельный рацион" : "Дневной рацион"
        plan.isWeekly = isWeekly
        plan.isFavorite = true
        plan.days = generatedDays
        modelContext.insert(plan)
        try? modelContext.save()
        statusBanner = "Рацион сохранён в избранные планы."
        HapticManager.shared.success()
    }

    private func pushToShoppingList() {
        let aggregated = MealPlanGenerator.aggregateShoppingList(from: generatedDays)
        let existing = (try? modelContext.fetch(FetchDescriptor<ShoppingListItemRecord>())) ?? []
        for item in aggregated {
            if let match = existing.first(where: { $0.name == item.name && !$0.isChecked }) {
                match.grams += item.grams
            } else {
                let record = ShoppingListItemRecord()
                record.name = item.name
                record.grams = item.grams
                modelContext.insert(record)
            }
        }
        try? modelContext.save()
        statusBanner = "Список покупок обновлён (\(aggregated.count) позиций)."
        HapticManager.shared.success()
    }
}
