import SwiftData
import SwiftUI

struct RecipeDetailView: View {
    @Environment(\.modelContext) private var modelContext
    let recipe: RecipeRecord

    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var chosenServings: Double = 1.0
    @State private var chosenMealSlot: MealSlot = .lunch
    @State private var addedToast = false

    private var isMinor: Bool { profiles.first?.isMinor ?? false }
    private var showCalories: Bool { !isMinor && (settingsList.first?.showCaloriesForAdult ?? true) }

    private var scaleFactor: Double {
        chosenServings / Double(max(1, recipe.servings))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("\(recipe.prepTimeMinutes) мин", systemImage: "clock")
                            Text("•")
                            Text(recipe.budgetTier.displayName)
                            Spacer()
                            Button {
                                recipe.isFavorite.toggle()
                                try? modelContext.save()
                                HapticManager.shared.selection()
                            } label: {
                                Image(systemName: recipe.isFavorite ? "heart.fill" : "heart")
                                    .font(.title3)
                                    .foregroundStyle(recipe.isFavorite ? Color.atletAccent : Color.atletTextSecondary)
                            }
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.atletTextSecondary)

                        Stepper("Порций для дневника/готовки: \(String(format: "%.1f", chosenServings))", value: $chosenServings, in: 0.5...6.0, step: 0.5)
                            .font(.subheadline.weight(.medium))

                        HStack(spacing: 10) {
                            if showCalories {
                                macroPill("Ккал", value: "\(Int((recipe.kcalPerServing * chosenServings).rounded()))", color: .atletAccent)
                            }
                            macroPill("Белки", value: "\(Int((recipe.proteinPerServing * chosenServings).rounded())) г", color: .atletSuccess)
                            macroPill("Жиры", value: "\(Int((recipe.fatPerServing * chosenServings).rounded())) г", color: .atletWarning)
                            macroPill("Углеводы", value: "\(Int((recipe.carbsPerServing * chosenServings).rounded())) г", color: .atletInfo)
                        }

                        Text("Клетчатка: \(String(format: "%.1f", recipe.fiberPerServing * chosenServings)) г (расчёт на основе базы ингредиентов)")
                            .font(.caption2)
                            .foregroundStyle(Color.atletTextSecondary)
                    }
                }

                // Ingredients
                AtletCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ингредиенты")
                            .font(.headline)
                        ForEach(recipe.ingredients) { ing in
                            HStack {
                                Text(ing.foodName)
                                    .font(.subheadline)
                                Spacer()
                                Text("\(Int((ing.grams * scaleFactor).rounded())) г")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                            if ing.id != recipe.ingredients.last?.id {
                                Divider()
                            }
                        }
                    }
                }

                // Steps
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Приготовление")
                            .font(.headline)
                        ForEach(Array(recipe.steps.enumerated()), id: \.offset) { idx, step in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(idx + 1)")
                                    .font(.caption.weight(.bold))
                                    .frame(width: 22, height: 22)
                                    .background(Color.atletAccent.opacity(0.14))
                                    .foregroundStyle(Color.atletAccent)
                                    .clipShape(Circle())
                                Text(step)
                                    .font(.subheadline)
                            }
                        }
                    }
                }

                if !recipe.substitutions.isEmpty || !recipe.allergens.isEmpty {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 8) {
                            if !recipe.substitutions.isEmpty {
                                Text("Возможные замены")
                                    .font(.headline)
                                ForEach(recipe.substitutions, id: \.self) { sub in
                                    Text("• \(sub)")
                                        .font(.caption)
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                            }
                            if !recipe.allergens.isEmpty {
                                Divider()
                                Text("Потенциальные аллергены: \(recipe.allergens.map(\.displayName).joined(separator: ", "))")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Color.atletWarning)
                            }
                        }
                    }
                }

                // Add to food diary
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Picker("Приём пищи", selection: $chosenMealSlot) {
                            ForEach(MealSlot.allCases) { slot in
                                Text(slot.displayName).tag(slot)
                            }
                        }
                        .pickerStyle(.segmented)

                        AtletPrimaryButton(title: addedToast ? "Добавлено в дневник!" : "Добавить в дневник питания", systemImage: "plus.circle.fill", tint: addedToast ? .atletSuccess : .atletAccent) {
                            addToFoodDiary()
                        }
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle(recipe.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if recipe.categories.contains(.breakfast) { chosenMealSlot = .breakfast }
            else if recipe.categories.contains(.dinner) { chosenMealSlot = .dinner }
            else if recipe.categories.contains(.snack) || recipe.categories.contains(.smoothie) { chosenMealSlot = .snack }
            else { chosenMealSlot = .lunch }
        }
    }

    private func macroPill(_ title: String, value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
            Text(title)
                .font(.caption2)
                .foregroundStyle(Color.atletTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func addToFoodDiary() {
        let entry = NutritionEntryRecord()
        entry.dateDayKey = NutritionCalculator.dayKey()
        entry.loggedAt = Date()
        entry.mealSlot = chosenMealSlot
        entry.itemName = recipe.name
        entry.recipeKey = recipe.key
        entry.servings = chosenServings
        entry.grams = recipe.ingredients.reduce(0.0) { $0 + $1.grams * scaleFactor }
        entry.kcal = (recipe.kcalPerServing * chosenServings * 10).rounded() / 10
        entry.protein = (recipe.proteinPerServing * chosenServings * 10).rounded() / 10
        entry.fat = (recipe.fatPerServing * chosenServings * 10).rounded() / 10
        entry.carbs = (recipe.carbsPerServing * chosenServings * 10).rounded() / 10
        entry.fiber = (recipe.fiberPerServing * chosenServings * 10).rounded() / 10

        modelContext.insert(entry)
        try? modelContext.save()
        HapticManager.shared.success()
        addedToast = true
    }
}
