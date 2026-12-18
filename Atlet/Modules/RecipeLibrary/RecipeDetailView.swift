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
    @State private var shoppingAddedToast = false
    @State private var showCookingMode = false

    private var isMinor: Bool { profiles.first?.isMinor ?? false }
    private var showCalories: Bool { !isMinor && (settingsList.first?.showCaloriesForAdult ?? true) }
    private var meta: RecipeRichMetadata? { SeedMediaCatalog.shared.recipeMeta(forKey: recipe.key) }

    private var scaleFactor: Double {
        chosenServings / Double(max(1, recipe.servings))
    }

    private var shareRecipeText: String {
        let ings = recipe.ingredients.map { "• \($0.foodName): \(Int(($0.grams * scaleFactor).rounded())) г" }.joined(separator: "\n")
        let stepsText = recipe.steps.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        return "\(recipe.name) (\(recipe.prepTimeMinutes) мин)\n\nИнгредиенты:\n\(ings)\n\nПриготовление:\n\(stepsText)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                // Hero Dish Photo
                ZStack(alignment: .bottomLeading) {
                    RetinaBundleImage(
                        relativePath: meta?.dishImage,
                        fallbackSymbol: "fork.knife",
                        maxPixelSize: 960,
                        contentMode: .fill
                    )
                    .frame(height: 225)
                    .frame(maxWidth: .infinity)
                    .clipped()

                    LinearGradient(
                        colors: [.clear, Color.black.opacity(0.75)],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    HStack(spacing: 8) {
                        badgePill("\(recipe.prepTimeMinutes) мин", icon: "clock")
                        if let meta {
                            badgePill(meta.difficultyDisplayName, icon: "flame")
                        }
                        badgePill(recipe.budgetTier.displayName, icon: "rublesign.circle")
                        Spacer()
                        Button {
                            recipe.isFavorite.toggle()
                            try? modelContext.save()
                            HapticManager.shared.selection()
                        } label: {
                            Image(systemName: recipe.isFavorite ? "heart.fill" : "heart")
                                .font(.title3)
                                .foregroundStyle(recipe.isFavorite ? Color.atletAccent : .white)
                                .padding(9)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                        }
                    }
                    .padding(14)
                }
                .clipShape(RoundedRectangle(cornerRadius: AtletMetrics.cardCornerRadius, style: .continuous))

                // Start Cooking Mode CTA
                AtletPrimaryButton(title: "Начать готовку (пошагово)", systemImage: "play.circle.fill") {
                    showCookingMode = true
                }

                // Description, Meta & Macros
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        if let meta, !meta.description.isEmpty {
                            Text(meta.description)
                                .font(.subheadline)
                                .foregroundStyle(Color.atletTextPrimary)
                            Divider()
                        }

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

                        if let meta {
                            Text("На 100 г: \(showCalories ? "\(Int(meta.kcalPer100g.rounded())) ккал • " : "")Б \(String(format: "%.1f", meta.proteinPer100g)) Ж \(String(format: "%.1f", meta.fatPer100g)) У \(String(format: "%.1f", meta.carbsPer100g)) • Масса порции ~\(Int((meta.totalWeightGrams / Double(max(1, recipe.servings))).rounded())) г")
                                .font(.caption2)
                                .foregroundStyle(Color.atletTextSecondary)
                        }

                        Text("Клетчатка: \(String(format: "%.1f", recipe.fiberPerServing * chosenServings)) г • \(meta?.nutritionSource ?? "Расчёт по базе ингредиентов")")
                            .font(.caption2)
                            .foregroundStyle(Color.atletTextSecondary)
                    }
                }

                // Equipment & Storage
                if let meta, (!meta.equipment.isEmpty || !meta.storageAdvice.isEmpty) {
                    AtletCard {
                        VStack(alignment: .leading, spacing: 8) {
                            if !meta.equipment.isEmpty {
                                Text("Понадобится")
                                    .font(.headline)
                                Text(meta.equipment.joined(separator: " • "))
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                            if !meta.storageAdvice.isEmpty {
                                Divider()
                                Label(meta.storageAdvice, systemImage: "snowflake")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                        }
                    }
                }

                // Ingredients
                AtletCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Ингредиенты")
                                .font(.headline)
                            Spacer()
                            Button(shoppingAddedToast ? "В списке ✓" : "+ В покупки") {
                                addIngredientsToShoppingList()
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(shoppingAddedToast ? Color.atletSuccess : Color.atletAccent)
                        }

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
                                    .frame(width: 24, height: 24)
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
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareRecipeText) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .fullScreenCover(isPresented: $showCookingMode) {
            CookingModeView(recipe: recipe, servings: chosenServings)
        }
        .onAppear {
            if recipe.categories.contains(.breakfast) { chosenMealSlot = .breakfast }
            else if recipe.categories.contains(.dinner) { chosenMealSlot = .dinner }
            else if recipe.categories.contains(.snack) || recipe.categories.contains(.smoothie) { chosenMealSlot = .snack }
            else { chosenMealSlot = .lunch }
        }
    }

    private func badgePill(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(.ultraThinMaterial)
            .foregroundStyle(.white)
            .clipShape(Capsule())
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

    private func addIngredientsToShoppingList() {
        let existing = (try? modelContext.fetch(FetchDescriptor<ShoppingListItemRecord>())) ?? []
        for ing in recipe.ingredients {
            let scaledGrams = (ing.grams * scaleFactor).rounded()
            if let match = existing.first(where: { $0.name == ing.foodName && !$0.isChecked }) {
                match.grams += scaledGrams
            } else {
                let record = ShoppingListItemRecord()
                record.name = ing.foodName
                record.grams = scaledGrams
                modelContext.insert(record)
            }
        }
        try? modelContext.save()
        HapticManager.shared.success()
        shoppingAddedToast = true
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
        AppPreferencesStore.shared.recordCookedRecipe(recipe.key)
        HapticManager.shared.success()
        addedToast = true
    }
}
