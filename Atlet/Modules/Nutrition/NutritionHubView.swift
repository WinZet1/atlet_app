import SwiftData
import SwiftUI

struct NutritionHubView: View {
    @Query private var profiles: [UserProfile]
    @Query private var recipes: [RecipeRecord]
    @Query private var allEntries: [NutritionEntryRecord]
    @Query private var waterRecords: [WaterIntakeRecord]
    @Query private var settingsList: [UserSettingsRecord]

    private var profile: UserProfile { profiles.first ?? UserProfile() }
    private var todayKey: String { NutritionCalculator.dayKey() }
    private var todayEntries: [NutritionEntryRecord] { allEntries.filter { $0.dateDayKey == todayKey } }
    private var showCalories: Bool { !profile.isMinor && (settingsList.first?.showCaloriesForAdult ?? true) }
    private var targets: NutritionTargets { NutritionCalculator.calculateTargets(for: profile, showCaloriesForAdult: showCalories) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AtletMetrics.sectionSpacing) {
                    // Age-appropriate guidance card
                    AtletCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(targets.headlineNote)
                                .font(.headline)
                            Text(targets.detailedGuidance)
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)

                            if targets.isMinorSafeMode {
                                Divider()
                                ForEach(targets.teenChecklist, id: \.self) { tip in
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Color.atletSuccess)
                                            .font(.caption)
                                        Text(tip)
                                            .font(.caption)
                                    }
                                }
                            } else if let kcal = targets.targetKcal,
                                      let p = targets.proteinGrams,
                                      let f = targets.fatGrams,
                                      let c = targets.carbsGrams {
                                Divider()
                                let loggedKcal = todayEntries.reduce(0.0) { $0 + $1.kcal }
                                HStack {
                                    Text("Сегодня: \(Int(loggedKcal.rounded())) / \(Int(kcal)) ккал")
                                        .font(.subheadline.weight(.bold))
                                    Spacer()
                                    Text("Б \(Int(p)) • Ж \(Int(f)) • У \(Int(c))")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                            }
                        }
                    }

                    // Primary actions
                    NavigationLink {
                        FoodDiaryView()
                    } label: {
                        AtletCard {
                            HStack {
                                Image(systemName: "book.pages.fill")
                                    .font(.title2)
                                    .foregroundStyle(Color.atletAccent)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Открыть дневник питания")
                                        .font(.headline)
                                        .foregroundStyle(Color.atletTextPrimary)
                                    let waterMl = waterRecords.first(where: { $0.dateDayKey == todayKey })?.milliliters ?? 0
                                    Text("Записей сегодня: \(todayEntries.count) • Вода: \(waterMl) мл")
                                        .font(.caption)
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        NavigationLink {
                            RecipeLibraryView()
                        } label: {
                            navTile(title: "Рецепты", subtitle: "\(recipes.count) блюд", icon: "fork.knife", color: .atletSuccess)
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            MealPlannerView()
                        } label: {
                            navTile(title: "Авто-рацион", subtitle: "На день и неделю", icon: "wand.and.stars", color: .atletInfo)
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            ShoppingListView()
                        } label: {
                            navTile(title: "Список покупок", subtitle: "Авто-сборка", icon: "cart.fill", color: .atletWarning)
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            AddFoodEntryView(mealSlot: .snack, dayKey: todayKey)
                        } label: {
                            navTile(title: "Сканер и продукты", subtitle: "Штрихкод / база", icon: "barcode.viewfinder", color: .atletAccent)
                        }
                        .buttonStyle(.plain)
                    }

                    Text(OpenFoodFactsClient.attributionText)
                        .font(.caption2)
                        .foregroundStyle(Color.atletTextSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(AtletMetrics.screenPadding)
            }
            .background(Color.atletBackground)
            .navigationTitle("Питание")
        }
    }

    private func navTile(title: String, subtitle: String, icon: String, color: Color) -> some View {
        AtletCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.atletTextPrimary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)
            }
        }
    }
}
