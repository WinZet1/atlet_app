import SwiftData
import SwiftUI

struct RecipeLibraryView: View {
    @Query(sort: \RecipeRecord.name) private var recipes: [RecipeRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var prefs = AppPreferencesStore.shared
    @State private var searchText = ""
    @State private var selectedCategory: RecipeCategory?
    @State private var onlyFavorites = false
    @State private var onlyRecent = false
    @State private var maxPrepMinutes: Int = 90
    @State private var minProteinGrams: Double = 0
    @State private var onlyBudget = false
    @State private var onlySafeAllergens = true
    @State private var selectedPreference: DietaryPreference?
    @State private var ingredientFilter = ""
    @State private var showFilterSheet = false

    private let featuredCategories: [RecipeCategory] = [
        .breakfast, .lunch, .dinner, .snack, .meat, .fishSeafood,
        .salad, .soup, .pasta, .sideDish, .bakery, .dessert,
        .asian, .european, .russian, .highProtein, .homeStyle,
        .fastFood, .drinks, .quickBudget
    ]

    private var userAllergies: Set<Allergen> { Set(profiles.first?.allergies ?? []) }
    private var showCalories: Bool { !(profiles.first?.isMinor ?? false) && (settingsList.first?.showCaloriesForAdult ?? true) }

    private var filtered: [RecipeRecord] {
        let recentSet = Set(prefs.recentlyCookedRecipeKeys)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let ingNeedle = ingredientFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return recipes.filter { rec in
            if onlyFavorites && !rec.isFavorite { return false }
            if onlyRecent && !recentSet.contains(rec.key) { return false }
            if let cat = selectedCategory, !rec.categories.contains(cat) { return false }
            if rec.prepTimeMinutes > maxPrepMinutes { return false }
            if rec.proteinPerServing < minProteinGrams { return false }
            if onlyBudget && rec.budgetTier != .budget { return false }
            if onlySafeAllergens && !userAllergies.isDisjoint(with: Set(rec.allergens)) { return false }
            if let pref = selectedPreference, !rec.dietaryTags.contains(pref) { return false }

            if !ingNeedle.isEmpty {
                let hasIng = rec.ingredients.contains { $0.foodName.lowercased().contains(ingNeedle) }
                if !hasIng { return false }
            }

            if !query.isEmpty {
                let matchesName = rec.name.lowercased().contains(query)
                let matchesIng = rec.ingredients.contains { $0.foodName.lowercased().contains(query) }
                if !matchesName && !matchesIng { return false }
            }
            return true
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            categoryBar

            if filtered.isEmpty {
                ScrollView {
                    EmptyStateCard(
                        title: "Рецепты не найдены",
                        message: "Смягчите фильтры по времени, белку или ингредиентам.",
                        systemImage: "fork.knife",
                        actionTitle: "Сбросить фильтры"
                    ) {
                        selectedCategory = nil
                        onlyFavorites = false
                        onlyRecent = false
                        maxPrepMinutes = 90
                        minProteinGrams = 0
                        onlyBudget = false
                        selectedPreference = nil
                        ingredientFilter = ""
                        searchText = ""
                    }
                    .padding()
                }
                .background(Color.atletBackground)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(filtered) { recipe in
                            NavigationLink {
                                RecipeDetailView(recipe: recipe)
                            } label: {
                                recipeCard(recipe)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(AtletMetrics.screenPadding)
                }
                .background(Color.atletBackground)
            }
        }
        .navigationTitle("Рецепты (\(filtered.count))")
        .searchable(text: $searchText, prompt: "Название блюда или ингредиент")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showFilterSheet = true
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
                .accessibilityLabel("Фильтры рецептов")
            }
        }
        .sheet(isPresented: $showFilterSheet) {
            NavigationStack {
                Form {
                    Section("Время и состав") {
                        Stepper("До \(maxPrepMinutes) минут", value: $maxPrepMinutes, in: 5...120, step: 5)
                        Stepper("Минимум белка: \(Int(minProteinGrams)) г", value: $minProteinGrams, in: 0...55, step: 5)
                        TextField("Есть продукт (напр. творог, гречка)", text: $ingredientFilter)
                    }
                    Section("Предпочтения и бюджет") {
                        Toggle("Только бюджетные рецепты", isOn: $onlyBudget)
                        Toggle("Исключать мои аллергены", isOn: $onlySafeAllergens)
                        Picker("Тип питания", selection: $selectedPreference) {
                            Text("Любой").tag(DietaryPreference?.none)
                            ForEach(DietaryPreference.allCases) { p in
                                Text(p.displayName).tag(DietaryPreference?.some(p))
                            }
                        }
                    }
                }
                .navigationTitle("Фильтры рецептов")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Готово") { showFilterSheet = false }
                    }
                }
            }
        }
    }

    private func recipeCard(_ recipe: RecipeRecord) -> some View {
        let meta = SeedMediaCatalog.shared.recipeMeta(forKey: recipe.key)
        return AtletCard(padding: 10) {
            HStack(spacing: 12) {
                RetinaBundleImage(
                    relativePath: meta?.dishImage,
                    fallbackSymbol: "fork.knife",
                    maxPixelSize: 320,
                    contentMode: .fill
                )
                .frame(width: 86, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(recipe.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.atletTextPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 4)
                        if recipe.isFavorite {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(Color.atletAccent)
                                .font(.caption)
                        }
                    }

                    if let desc = meta?.description, !desc.isEmpty {
                        Text(desc)
                            .font(.caption2)
                            .foregroundStyle(Color.atletTextSecondary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 7) {
                        Label("\(recipe.prepTimeMinutes) мин", systemImage: "clock")
                        if showCalories {
                            Text("•")
                            Text("\(Int(recipe.kcalPerServing.rounded())) ккал")
                                .foregroundStyle(Color.atletAccent)
                        }
                        Text("•")
                        Text("Б \(Int(recipe.proteinPerServing.rounded()))г")
                            .foregroundStyle(Color.atletSuccess)
                        Text("Ж \(Int(recipe.fatPerServing.rounded()))")
                        Text("У \(Int(recipe.carbsPerServing.rounded()))")
                    }
                    .font(.caption2.weight(.medium).monospacedDigit())
                    .foregroundStyle(Color.atletTextSecondary)
                    .lineLimit(1)
                }
            }
        }
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "Все", isSelected: selectedCategory == nil && !onlyFavorites && !onlyRecent) {
                    selectedCategory = nil
                    onlyFavorites = false
                    onlyRecent = false
                }
                FilterChip(title: "Избранное", isSelected: onlyFavorites, systemImage: "heart.fill") {
                    onlyFavorites.toggle()
                    if onlyFavorites { onlyRecent = false }
                }
                if !prefs.recentlyCookedRecipeKeys.isEmpty {
                    FilterChip(title: "Недавние", isSelected: onlyRecent, systemImage: "clock.arrow.circlepath") {
                        onlyRecent.toggle()
                        if onlyRecent { onlyFavorites = false }
                    }
                }
                ForEach(featuredCategories) { cat in
                    FilterChip(title: cat.displayName, isSelected: selectedCategory == cat) {
                        selectedCategory = (selectedCategory == cat) ? nil : cat
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Color.atletSurface)
    }
}
