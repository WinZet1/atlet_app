import SwiftData
import SwiftUI

struct NutritionHubView: View {
    @Query private var profiles: [UserProfile]
    @Query private var recipes: [RecipeRecord]
    @Query private var allEntries: [NutritionEntryRecord]
    @Query private var waterRecords: [WaterIntakeRecord]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var showPhotoAnalyzer = false

    private var profile: UserProfile { profiles.first ?? UserProfile() }
    private var todayKey: String { NutritionCalculator.dayKey() }
    private var todayEntries: [NutritionEntryRecord] { allEntries.filter { $0.dateDayKey == todayKey } }
    private var showCalories: Bool { !profile.isMinor && (settingsList.first?.showCaloriesForAdult ?? true) }
    private var targets: NutritionTargets { NutritionCalculator.calculateTargets(for: profile, showCaloriesForAdult: showCalories) }

    private var featuredRecipes: [RecipeRecord] {
        let userAllergies = Set(profile.allergies)
        return recipes
            .filter { userAllergies.isDisjoint(with: Set($0.allergens)) }
            .prefix(8)
            .map { $0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AtletMetrics.sectionSpacing) {
                    // Prominent AI Dish Photo Recognition CTA
                    Button {
                        HapticManager.shared.primaryButton()
                        showPhotoAnalyzer = true
                    } label: {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(Color.atletAccentGradient)
                                    .frame(width: 48, height: 48)
                                Image(systemName: "camera.viewfinder")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Распознать блюдо по фото")
                                    .font(.headline)
                                    .foregroundStyle(Color.atletTextPrimary)
                                Text("Оценка тарелки, этикетки OCR или текстом")
                                    .font(.caption)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                            Spacer()
                            Image(systemName: "sparkles")
                                .font(.title3)
                                .foregroundStyle(Color.atletAccent)
                        }
                        .padding(14)
                        .atletLiquidGlass(in: RoundedRectangle(cornerRadius: AtletMetrics.cardCornerRadius, style: .continuous), style: .tinted(.atletAccent), interactive: true)
                    }
                    .buttonStyle(LiquidGlassButtonStyle())

                    // Macro summary & targets card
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
                                let loggedP = todayEntries.reduce(0.0) { $0 + $1.protein }
                                let loggedF = todayEntries.reduce(0.0) { $0 + $1.fat }
                                let loggedC = todayEntries.reduce(0.0) { $0 + $1.carbs }
                                HStack(spacing: 14) {
                                    MacroProgressRingView(
                                        progress: loggedKcal / max(1, kcal),
                                        centerTitle: "\(Int(loggedKcal.rounded()))",
                                        centerSubtitle: "/ \(Int(kcal))",
                                        tint: .atletAccent,
                                        lineWidth: 9
                                    )
                                    .frame(width: 78, height: 78)

                                    VStack(alignment: .leading, spacing: 5) {
                                        Text("Б \(Int(loggedP.rounded())) / \(Int(p)) г")
                                            .foregroundStyle(Color.atletSuccess)
                                        Text("Ж \(Int(loggedF.rounded())) / \(Int(f)) г")
                                            .foregroundStyle(Color.atletWarning)
                                        Text("У \(Int(loggedC.rounded())) / \(Int(c)) г")
                                            .foregroundStyle(Color.atletInfo)
                                    }
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    Spacer()
                                }
                            }
                        }
                    }

                    // Food Diary Shortcut
                    NavigationLink {
                        FoodDiaryView()
                    } label: {
                        AtletCard {
                            HStack {
                                Image(systemName: "book.pages.fill")
                                    .font(.title2)
                                    .foregroundStyle(Color.atletAccent)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Дневник питания и вода")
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

                    // Action grid
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        NavigationLink {
                            RecipeLibraryView()
                        } label: {
                            navTile(title: "Рецепты", subtitle: "\(recipes.count) блюд с фото", icon: "fork.knife", color: .atletSuccess)
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            FridgeAndChefView()
                        } label: {
                            navTile(title: "Холодильник", subtitle: "Подбор по продуктам", icon: "refrigerator.fill", color: .atletAccent)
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
                    }

                    // Horizontal Featured Dishes Strip
                    if !featuredRecipes.isEmpty {
                        SectionHeaderView(title: "Популярные блюда")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(featuredRecipes) { rec in
                                    NavigationLink {
                                        RecipeDetailView(recipe: rec)
                                    } label: {
                                        AtletCard(padding: 0) {
                                            VStack(alignment: .leading, spacing: 0) {
                                                RetinaBundleImage(
                                                    relativePath: SeedMediaCatalog.shared.dishImage(forKey: rec.key),
                                                    fallbackSymbol: "fork.knife",
                                                    maxPixelSize: 360,
                                                    contentMode: .fill
                                                )
                                                .frame(width: 175, height: 110)
                                                .clipped()

                                                VStack(alignment: .leading, spacing: 3) {
                                                    Text(rec.name)
                                                        .font(.caption.weight(.bold))
                                                        .foregroundStyle(Color.atletTextPrimary)
                                                        .lineLimit(2)
                                                    Text("\(rec.prepTimeMinutes) мин • Б \(Int(rec.proteinPerServing))г")
                                                        .font(.caption2)
                                                        .foregroundStyle(Color.atletTextSecondary)
                                                }
                                                .padding(10)
                                            }
                                            .frame(width: 175)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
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
            .sheet(isPresented: $showPhotoAnalyzer) {
                FoodCameraAnalyzerView(mealSlot: .lunch, dayKey: todayKey)
            }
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
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)
                    .lineLimit(1)
            }
        }
    }
}
