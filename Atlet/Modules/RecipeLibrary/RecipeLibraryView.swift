import SwiftData
import SwiftUI

struct RecipeLibraryView: View {
    @Query(sort: \RecipeRecord.name) private var recipes: [RecipeRecord]
    @Query private var profiles: [UserProfile]

    @State private var searchText = ""
    @State private var selectedCategory: RecipeCategory?
    @State private var maxPrepMinutes: Int = 60
    @State private var minProteinGrams: Double = 0
    @State private var onlyBudget = false
    @State private var onlySafeAllergens = true
    @State private var selectedPreference: DietaryPreference?
    @State private var ingredientFilter = ""
    @State private var showFilterSheet = false

    private var userAllergies: Set<Allergen> { Set(profiles.first?.allergies ?? []) }

    private var filtered: [RecipeRecord] {
        recipes.filter { rec in
            if let cat = selectedCategory, !rec.categories.contains(cat) { return false }
            if rec.prepTimeMinutes > maxPrepMinutes { return false }
            if rec.proteinPerServing < minProteinGrams { return false }
            if onlyBudget && rec.budgetTier != .budget { return false }
            if onlySafeAllergens && !userAllergies.isDisjoint(with: Set(rec.allergens)) { return false }
            if let pref = selectedPreference, !rec.dietaryTags.contains(pref) { return false }

            if !ingredientFilter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let needle = ingredientFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let hasIng = rec.ingredients.contains { $0.foodName.lowercased().contains(needle) }
                if !hasIng { return false }
            }

            if !searchText.isEmpty && !rec.name.localizedCaseInsensitiveContains(searchText) {
                return false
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
                        maxPrepMinutes = 60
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
                List(filtered) { recipe in
                    NavigationLink {
                        RecipeDetailView(recipe: recipe)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(recipe.name)
                                    .font(.headline)
                                    .foregroundStyle(Color.atletTextPrimary)
                                Spacer()
                                if recipe.isFavorite {
                                    Image(systemName: "heart.fill")
                                        .foregroundStyle(Color.atletAccent)
                                        .font(.caption)
                                }
                            }

                            HStack(spacing: 8) {
                                Label("\(recipe.prepTimeMinutes) мин", systemImage: "clock")
                                Text("•")
                                Text("\(Int(recipe.kcalPerServing.rounded())) ккал")
                                Text("•")
                                Text("Б \(Int(recipe.proteinPerServing.rounded())) г")
                                    .foregroundStyle(Color.atletSuccess)
                                Text("Ж \(Int(recipe.fatPerServing.rounded()))")
                                Text("У \(Int(recipe.carbsPerServing.rounded()))")
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.atletTextSecondary)
                        }
                        .padding(.vertical, 3)
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Рецепты (\(filtered.count))")
        .searchable(text: $searchText, prompt: "Поиск блюда")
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
                        Stepper("До \(maxPrepMinutes) минут", value: $maxPrepMinutes, in: 5...90, step: 5)
                        Stepper("Минимум белка: \(Int(minProteinGrams)) г", value: $minProteinGrams, in: 0...45, step: 5)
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

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "Все", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(RecipeCategory.allCases) { cat in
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
