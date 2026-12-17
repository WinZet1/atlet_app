import SwiftData
import SwiftUI

struct AddFoodEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FoodProductRecord.name) private var foods: [FoodProductRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    let mealSlot: MealSlot
    let dayKey: String

    @State private var searchText = ""
    @State private var onlyFavorites = false
    @State private var selectedFood: FoodProductRecord?
    @State private var gramsInput: Double = 100
    @State private var showScanner = false
    @State private var showManualFoodSheet = false

    @State private var remoteResults: [OpenFoodFactsProductResult] = []
    @State private var isSearchingOnline = false
    @State private var statusMessage: String?

    private var isMinor: Bool { profiles.first?.isMinor ?? false }
    private var showCalories: Bool { !isMinor && (settingsList.first?.showCaloriesForAdult ?? true) }

    private var filteredLocal: [FoodProductRecord] {
        foods.filter { food in
            let favOk = !onlyFavorites || food.isFavorite
            let txtOk = searchText.isEmpty || food.name.localizedCaseInsensitiveContains(searchText) || food.brand.localizedCaseInsensitiveContains(searchText)
            return favOk && txtOk
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        AtletSecondaryButton(title: "Штрихкод", systemImage: "barcode.viewfinder") {
                            showScanner = true
                        }
                        AtletSecondaryButton(title: "Свой продукт", systemImage: "plus.circle") {
                            showManualFoodSheet = true
                        }
                    }

                    if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button {
                            Task { await searchOpenFoodFacts() }
                        } label: {
                            HStack {
                                Label("Искать «\(searchText)» в Open Food Facts", systemImage: "globe")
                                Spacer()
                                if isSearchingOnline { ProgressView() }
                            }
                        }
                    }

                    if let statusMessage {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundStyle(Color.atletWarning)
                    }
                }

                if !remoteResults.isEmpty {
                    Section("Результаты Open Food Facts (ODbL)") {
                        ForEach(remoteResults) { item in
                            Button {
                                cacheAndSelectRemote(item)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.atletTextPrimary)
                                    Text("\(item.brand.isEmpty ? "Без бренда" : item.brand) • \(showCalories ? "\(Int(item.kcalPer100g)) ккал • " : "")Б \(Int(item.proteinPer100g)) Ж \(Int(item.fatPer100g)) У \(Int(item.carbsPer100g)) на 100 г")
                                        .font(.caption)
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                            }
                        }
                    }
                }

                Section {
                    Toggle("Только избранные продукты", isOn: $onlyFavorites)
                }

                Section("Локальная база продуктов (\(filteredLocal.count))") {
                    ForEach(filteredLocal) { food in
                        Button {
                            selectedFood = food
                            gramsInput = food.defaultServingGrams
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(food.name)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(Color.atletTextPrimary)
                                    Text("\(food.defaultServingName) • \(showCalories ? "\(Int(food.kcalPer100g)) ккал • " : "")Б \(String(format: "%.1f", food.proteinPer100g)) Ж \(String(format: "%.1f", food.fatPer100g)) У \(String(format: "%.1f", food.carbsPer100g)) / 100 г")
                                        .font(.caption)
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                                Spacer()
                                if food.isFavorite {
                                    Image(systemName: "star.fill")
                                        .font(.caption)
                                        .foregroundStyle(Color.atletWarning)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Название продукта")
            .navigationTitle("Добавить в \(mealSlot.displayName.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .sheet(isPresented: $showScanner) {
                BarcodeScannerView { barcode in
                    Task { await lookupBarcode(barcode) }
                }
            }
            .sheet(isPresented: $showManualFoodSheet) {
                CreateCustomFoodSheet { created in
                    selectedFood = created
                    gramsInput = created.defaultServingGrams
                }
            }
            .sheet(item: $selectedFood) { food in
                portionPickerSheet(for: food)
            }
        }
    }

    @ViewBuilder
    private func portionPickerSheet(for food: FoodProductRecord) -> some View {
        let macros = NutritionCalculator.macrosForGrams(food: food, grams: gramsInput)
        NavigationStack {
            Form {
                Section("Продукт") {
                    HStack {
                        Text(food.name)
                            .font(.headline)
                        Spacer()
                        Button {
                            food.isFavorite.toggle()
                            try? modelContext.save()
                        } label: {
                            Image(systemName: food.isFavorite ? "star.fill" : "star")
                                .foregroundStyle(food.isFavorite ? Color.atletWarning : Color.atletTextSecondary)
                        }
                    }
                }

                Section("Вес и порция") {
                    HStack {
                        Text("Масса (г)")
                        Spacer()
                        TextField("100", value: $gramsInput, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }

                    HStack(spacing: 8) {
                        Button(food.defaultServingName) {
                            gramsInput = food.defaultServingGrams
                        }
                        .buttonStyle(.bordered)

                        Button("100 г") { gramsInput = 100 }
                            .buttonStyle(.bordered)

                        Button("200 г") { gramsInput = 200 }
                            .buttonStyle(.bordered)
                    }
                }

                Section("Пищевая ценность") {
                    if showCalories {
                        LabeledContent("Калории", value: "\(Int(macros.kcal.rounded())) ккал")
                    }
                    LabeledContent("Белки", value: "\(String(format: "%.1f", macros.protein)) г")
                    LabeledContent("Жиры", value: "\(String(format: "%.1f", macros.fat)) г")
                    LabeledContent("Углеводы", value: "\(String(format: "%.1f", macros.carbs)) г")
                    LabeledContent("Клетчатка", value: "\(String(format: "%.1f", macros.fiber)) г")
                }
            }
            .navigationTitle("Выбор порции")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Назад") { selectedFood = nil }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Добавить") {
                        let entry = NutritionEntryRecord()
                        entry.dateDayKey = dayKey
                        entry.loggedAt = Date()
                        entry.mealSlot = mealSlot
                        entry.itemName = food.name
                        entry.foodKey = food.key
                        entry.grams = gramsInput
                        entry.servings = gramsInput / max(1, food.defaultServingGrams)
                        entry.kcal = macros.kcal
                        entry.protein = macros.protein
                        entry.fat = macros.fat
                        entry.carbs = macros.carbs
                        entry.fiber = macros.fiber
                        modelContext.insert(entry)
                        try? modelContext.save()
                        HapticManager.shared.success()
                        selectedFood = nil
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }

    private func lookupBarcode(_ code: String) async {
        if let local = foods.first(where: { $0.barcode == code }) {
            selectedFood = local
            gramsInput = local.defaultServingGrams
            return
        }
        isSearchingOnline = true
        statusMessage = nil
        do {
            let result = try await OpenFoodFactsClient.shared.fetchProduct(barcode: code)
            cacheAndSelectRemote(result)
        } catch {
            statusMessage = error.localizedDescription
        }
        isSearchingOnline = false
    }

    private func searchOpenFoodFacts() async {
        isSearchingOnline = true
        statusMessage = nil
        do {
            remoteResults = try await OpenFoodFactsClient.shared.searchProducts(query: searchText)
            if remoteResults.isEmpty {
                statusMessage = "По вашему запросу ничего не найдено в Open Food Facts."
            }
        } catch {
            statusMessage = error.localizedDescription
        }
        isSearchingOnline = false
    }

    private func cacheAndSelectRemote(_ remote: OpenFoodFactsProductResult) {
        let record = FoodProductRecord()
        record.key = "off_\(remote.barcode ?? UUID().uuidString)"
        record.name = remote.name
        record.brand = remote.brand
        record.barcode = remote.barcode
        record.category = "Open Food Facts"
        record.kcalPer100g = remote.kcalPer100g
        record.proteinPer100g = remote.proteinPer100g
        record.fatPer100g = remote.fatPer100g
        record.carbsPer100g = remote.carbsPer100g
        record.fiberPer100g = remote.fiberPer100g
        record.defaultServingGrams = 100
        record.defaultServingName = "100 г"
        record.sourceRaw = "openFoodFacts"
        modelContext.insert(record)
        try? modelContext.save()

        selectedFood = record
        gramsInput = 100
    }
}

private struct CreateCustomFoodSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let onCreated: (FoodProductRecord) -> Void

    @State private var name = ""
    @State private var kcal = 150.0
    @State private var protein = 10.0
    @State private var fat = 5.0
    @State private var carbs = 15.0
    @State private var fiber = 2.0
    @State private var servingGrams = 100.0

    var body: some View {
        NavigationStack {
            Form {
                Section("Название") {
                    TextField("Например: Домашний творожный пудинг", text: $name)
                }
                Section("Пищевая ценность на 100 г (с упаковки)") {
                    numericField("Калории (ккал)", value: $kcal)
                    numericField("Белки (г)", value: $protein)
                    numericField("Жиры (г)", value: $fat)
                    numericField("Углеводы (г)", value: $carbs)
                    numericField("Клетчатка (г)", value: $fiber)
                    numericField("Стандартная порция (г)", value: $servingGrams)
                }
            }
            .navigationTitle("Свой продукт")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Сохранить") {
                        let food = FoodProductRecord()
                        food.key = "custom_food_\(UUID().uuidString)"
                        food.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        food.category = "Мои продукты"
                        food.kcalPer100g = max(0, kcal)
                        food.proteinPer100g = max(0, protein)
                        food.fatPer100g = max(0, fat)
                        food.carbsPer100g = max(0, carbs)
                        food.fiberPer100g = max(0, fiber)
                        food.defaultServingGrams = max(1, servingGrams)
                        food.defaultServingName = "\(Int(servingGrams)) г"
                        food.isCustom = true
                        food.sourceRaw = "user"
                        modelContext.insert(food)
                        try? modelContext.save()
                        onCreated(food)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func numericField(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
        }
    }
}
