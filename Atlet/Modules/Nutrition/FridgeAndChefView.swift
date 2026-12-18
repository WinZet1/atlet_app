import SwiftData
import SwiftUI

struct FridgeRecipeMatch: Identifiable {
    let id: UUID
    let recipe: RecipeRecord
    let matchPercent: Int
    let matchedCount: Int
    let missingIngredients: [String]
}

enum FridgeChefEngine {
    static func matchRecipes(
        recipes: [RecipeRecord],
        fridgeItems: [FridgeIngredientItem],
        allergies: Set<Allergen>,
        maxPrepMinutes: Int = 90,
        limit: Int = 40
    ) -> [FridgeRecipeMatch] {
        let normalizedFridge = fridgeItems.map { $0.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !normalizedFridge.isEmpty else { return [] }

        let safe = recipes.filter { rec in
            allergies.isDisjoint(with: Set(rec.allergens)) && rec.prepTimeMinutes <= maxPrepMinutes
        }

        var ranked: [FridgeRecipeMatch] = []
        for rec in safe {
            var matched = 0
            var missing: [String] = []
            for ing in rec.ingredients {
                let ingLower = ing.foodName.lowercased()
                let isInFridge = normalizedFridge.contains { f in
                    let prefix = String(f.prefix(max(3, f.count - 1)))
                    return ingLower.contains(f) || ingLower.contains(prefix)
                }
                if isInFridge {
                    matched += 1
                } else {
                    missing.append(ing.foodName)
                }
            }
            guard matched > 0 else { continue }
            let pct = Int((Double(matched) / Double(max(1, rec.ingredients.count)) * 100.0).rounded())
            ranked.append(
                FridgeRecipeMatch(
                    id: rec.id,
                    recipe: rec,
                    matchPercent: pct,
                    matchedCount: matched,
                    missingIngredients: missing
                )
            )
        }

        return ranked
            .sorted {
                if $0.matchPercent != $1.matchPercent { return $0.matchPercent > $1.matchPercent }
                if $0.missingIngredients.count != $1.missingIngredients.count { return $0.missingIngredients.count < $1.missingIngredients.count }
                return $0.recipe.prepTimeMinutes < $1.recipe.prepTimeMinutes
            }
            .prefix(limit)
            .map { $0 }
    }
}

struct FridgeAndChefView: View {
    @Query private var recipes: [RecipeRecord]
    @Query private var profiles: [UserProfile]

    @State private var prefs = AppPreferencesStore.shared
    @State private var newItemName = ""
    @State private var newItemGrams = 200.0
    @State private var maxPrepMinutes = 45

    private let quickStaples = [
        "Куриная грудка", "Яйца", "Творог 5%", "Гречка", "Рис",
        "Овсяные хлопья", "Помидоры", "Огурцы", "Банан", "Молоко 2.5%"
    ]

    private var userAllergies: Set<Allergen> { Set(profiles.first?.allergies ?? []) }

    private var matches: [FridgeRecipeMatch] {
        FridgeChefEngine.matchRecipes(
            recipes: recipes,
            fridgeItems: prefs.fridgeItems,
            allergies: userAllergies,
            maxPrepMinutes: maxPrepMinutes
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AtletMetrics.sectionSpacing) {
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Что у вас есть дома?")
                            .font(.headline)

                        HStack {
                            TextField("Продукт (напр. творог)", text: $newItemName)
                                .textFieldStyle(.roundedBorder)
                            Button("Добавить") {
                                prefs.addFridgeItem(name: newItemName, grams: newItemGrams)
                                newItemName = ""
                                HapticManager.shared.selection()
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickStaples, id: \.self) { staple in
                                    Button("+ \(staple)") {
                                        prefs.addFridgeItem(name: staple, grams: 250)
                                        HapticManager.shared.selection()
                                    }
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.atletSecondarySurface)
                                    .clipShape(Capsule())
                                }
                            }
                        }

                        if !prefs.fridgeItems.isEmpty {
                            Divider()
                            ForEach(prefs.fridgeItems) { item in
                                HStack {
                                    Text(item.name)
                                        .font(.subheadline)
                                    Spacer()
                                    Text("\(Int(item.grams)) г")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(Color.atletTextSecondary)
                                    Button(role: .destructive) {
                                        prefs.fridgeItems.removeAll { $0.id == item.id }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(Color.atletTextSecondary)
                                    }
                                }
                            }
                        }

                        Stepper("Время готовки до \(maxPrepMinutes) мин", value: $maxPrepMinutes, in: 10...90, step: 5)
                            .font(.subheadline)
                    }
                }

                if prefs.fridgeItems.isEmpty {
                    EmptyStateCard(
                        title: "Добавьте продукты",
                        message: "Офлайн ИИ-Шеф сразу подберёт рецепты из базы \(recipes.count) блюд с максимальным совпадением ингредиентов.",
                        systemImage: "refrigerator.fill"
                    )
                } else if matches.isEmpty {
                    EmptyStateCard(
                        title: "Совпадений пока нет",
                        message: "Добавьте ещё 1–2 базовых продукта (яйца, крупа, мясо или овощи) или увеличьте время готовки.",
                        systemImage: "fork.knife"
                    )
                } else {
                    SectionHeaderView(title: "Подобрано рецептов (\(matches.count))")
                    ForEach(matches) { match in
                        NavigationLink {
                            RecipeDetailView(recipe: match.recipe)
                        } label: {
                            AtletCard(padding: 12) {
                                HStack(spacing: 12) {
                                    RetinaBundleImage(
                                        relativePath: SeedMediaCatalog.shared.dishImage(forKey: match.recipe.key),
                                        fallbackSymbol: "fork.knife",
                                        maxPixelSize: 280,
                                        contentMode: .fill
                                    )
                                    .frame(width: 72, height: 64)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(match.recipe.name)
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(Color.atletTextPrimary)
                                                .lineLimit(2)
                                            Spacer()
                                            Text("\(match.matchPercent)%")
                                                .font(.caption.weight(.bold))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.atletSuccess.opacity(0.16))
                                                .foregroundStyle(Color.atletSuccess)
                                                .clipShape(Capsule())
                                        }
                                        Text("\(match.recipe.prepTimeMinutes) мин • \(Int(match.recipe.kcalPerServing)) ккал • Б \(Int(match.recipe.proteinPerServing)) г")
                                            .font(.caption2)
                                            .foregroundStyle(Color.atletTextSecondary)
                                        if !match.missingIngredients.isEmpty {
                                            Text("Докупить: \(match.missingIngredients.prefix(3).joined(separator: ", "))")
                                                .font(.caption2)
                                                .foregroundStyle(Color.atletWarning)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(AtletMetrics.screenPadding)
        }
        .background(Color.atletBackground)
        .navigationTitle("Холодильник и ИИ-Шеф")
    }
}
