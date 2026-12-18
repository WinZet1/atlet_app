import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct FoodCameraAnalyzerView: View {
    enum InputMode: String, CaseIterable, Identifiable {
        case platePhoto = "Фото блюда"
        case labelOCR = "Этикетка (OCR)"
        case textNote = "Текстом"

        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var foods: [FoodProductRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]

    let mealSlot: MealSlot
    let dayKey: String

    @State private var prefs = AppPreferencesStore.shared
    @State private var inputMode: InputMode = .platePhoto
    @State private var chosenMealSlot: MealSlot
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var capturedImage: UIImage?
    @State private var showCameraSheet = false
    @State private var totalGramsInput: Double = 350
    @State private var textDescription = ""

    @State private var isAnalyzing = false
    @State private var analysisResult: FoodAnalysisResult?
    @State private var selectedComponentIndex: Int?
    @State private var labelOCRResult: LabelOCRResult?
    @State private var saveToPersonalMemory = true
    @State private var showManualComponentSheet = false
    @State private var cameraUnavailableAlert = false
    @FocusState private var isInputFocused: Bool

    private var profile: UserProfile { profiles.first ?? UserProfile() }
    private var showCalories: Bool { !profile.isMinor && (settingsList.first?.showCaloriesForAdult ?? true) }

    init(mealSlot: MealSlot = .lunch, dayKey: String = NutritionCalculator.dayKey()) {
        self.mealSlot = mealSlot
        self.dayKey = dayKey
        _chosenMealSlot = State(initialValue: mealSlot)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AtletMetrics.sectionSpacing) {
                    Picker("Режим", selection: $inputMode) {
                        ForEach(InputMode.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Приём пищи", selection: $chosenMealSlot) {
                        ForEach(MealSlot.allCases) { s in
                            Text(s.displayName).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch inputMode {
                    case .platePhoto:
                        platePhotoSection
                    case .labelOCR:
                        labelOCRSection
                    case .textNote:
                        textMealSection
                    }
                }
                .padding(AtletMetrics.screenPadding)
            }
            .background(Color.atletBackground)
            .navigationTitle("Распознавание еды")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") { isInputFocused = false }
                        .fontWeight(.semibold)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .sheet(isPresented: $showCameraSheet) {
                NativeCameraPickerSheet { image in
                    capturedImage = image
                    analysisResult = nil
                    labelOCRResult = nil
                    if inputMode == .labelOCR {
                        Task { await runLabelOCR(on: image) }
                    } else {
                        Task { await runFoodPhotoAnalysis() }
                    }
                }
            }
            .sheet(isPresented: $showManualComponentSheet) {
                AddComponentFromFoodsSheet(foods: foods) { pickedFood, grams in
                    appendFoodComponent(pickedFood, grams: grams)
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        capturedImage = img
                        analysisResult = nil
                        labelOCRResult = nil
                        if inputMode == .labelOCR {
                            await runLabelOCR(on: img)
                        } else {
                            await runFoodPhotoAnalysis()
                        }
                    }
                }
            }
            .alert("Камера недоступна", isPresented: $cameraUnavailableAlert) {
                Button("ОК") {}
            } message: {
                Text("На этом устройстве или в симуляторе камера не обнаружена. Выберите снимок блюда из галереи.")
            }
        }
    }

    // MARK: - Plate Photo AI Mode

    private var platePhotoSection: some View {
        VStack(spacing: 14) {
            AtletCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Режим: \(prefs.foodVisionMode.displayName)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.atletAccent)

                    HStack(spacing: 10) {
                        AtletPrimaryButton(title: "Сфотографировать", systemImage: "camera.fill") {
                            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                showCameraSheet = true
                            } else {
                                cameraUnavailableAlert = true
                            }
                        }

                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Из галереи", systemImage: "photo.on.rectangle")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.atletAccent)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                                .background(Color.atletAccent.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: AtletMetrics.buttonCornerRadius, style: .continuous))
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Общий вес порции (указываете вы):")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            TextField("350", value: $totalGramsInput, format: .number)
                                .keyboardType(.decimalPad)
                                .focused($isInputFocused)
                                .multilineTextAlignment(.trailing)
                                .font(.headline.monospacedDigit())
                                .frame(width: 78)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Color.atletSecondarySurface)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            Text("г")
                                .font(.subheadline.weight(.semibold))
                        }

                        HStack(spacing: 8) {
                            ForEach([200, 300, 400, 500], id: \.self) { g in
                                Button("\(g) г") {
                                    totalGramsInput = Double(g)
                                    rebalanceAfterWeightChange()
                                    HapticManager.shared.selection()
                                }
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Int(totalGramsInput) == g ? Color.atletAccent : Color.atletSecondarySurface)
                                .foregroundStyle(Int(totalGramsInput) == g ? .white : Color.atletTextPrimary)
                                .clipShape(Capsule())
                            }
                        }
                    }
                }
            }

            if isAnalyzing {
                AtletCard {
                    VStack(spacing: 12) {
                        ProgressView()
                            .controlSize(.large)
                        Text("Нейросеть анализирует сегменты тарелки и плотность продуктов...")
                            .font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                }
            }

            if let capturedImage {
                visualSegmentationPreview(image: capturedImage)
            }

            if let result = analysisResult {
                analysisResultEditor(result)
            }
        }
    }

    private func visualSegmentationPreview(image: UIImage) -> some View {
        AtletCard(padding: 8) {
            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                if let result = analysisResult {
                    GeometryReader { geo in
                        ForEach(Array(result.components.enumerated()), id: \.element.id) { idx, comp in
                            let rect = CGRect(
                                x: comp.boundingBoxNormalized.minX * geo.size.width,
                                y: comp.boundingBoxNormalized.minY * geo.size.height,
                                width: comp.boundingBoxNormalized.width * geo.size.width,
                                height: comp.boundingBoxNormalized.height * geo.size.height
                            )
                            let isSelected = selectedComponentIndex == idx
                            Button {
                                selectedComponentIndex = (selectedComponentIndex == idx) ? nil : idx
                                HapticManager.shared.selection()
                            } label: {
                                ZStack(alignment: .topLeading) {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill((isSelected ? Color.atletAccent : Color.atletSuccess).opacity(isSelected ? 0.22 : 0.14))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(isSelected ? Color.atletAccent : Color.atletSuccess, lineWidth: isSelected ? 2.2 : 1.5)
                                        )
                                    Text("\(comp.name) • \(Int(comp.grams.rounded())) г")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(isSelected ? Color.atletAccent : Color.black.opacity(0.65))
                                        .clipShape(Capsule())
                                        .padding(4)
                                }
                            }
                            .buttonStyle(.plain)
                            .frame(width: max(60, rect.width), height: max(46, rect.height))
                            .position(x: rect.midX, y: rect.midY)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func analysisResultEditor(_ result: FoodAnalysisResult) -> some View {
        VStack(spacing: 12) {
            if let qNote = result.imageQualityNote {
                InlineBannerView(kind: .warning, title: "Качество снимка", message: qNote)
            }

            AtletCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(result.dishTitle)
                                .font(.headline)
                            Text(result.uncertaintyNote)
                                .font(.caption2)
                                .foregroundStyle(Color.atletTextSecondary)
                        }
                        Spacer()
                        if result.matchedFromPersonalMemory {
                            Label("Память", systemImage: "brain.head.profile")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.atletSuccess.opacity(0.15))
                                .foregroundStyle(Color.atletSuccess)
                                .clipShape(Capsule())
                        }
                    }

                    if !profile.isMinor && showCalories {
                        HStack {
                            Text("Итого: \(Int(result.totalKcal.rounded())) ккал")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color.atletAccent)
                            Spacer()
                            Text("Б \(Int(result.totalProtein.rounded())) • Ж \(Int(result.totalFat.rounded())) • У \(Int(result.totalCarbs.rounded())) г")
                                .font(.caption.weight(.semibold).monospacedDigit())
                        }
                    } else {
                        Text("Питательные вещества: Б \(Int(result.totalProtein.rounded())) • Ж \(Int(result.totalFat.rounded())) • У \(Int(result.totalCarbs.rounded())) г")
                            .font(.caption.weight(.semibold))
                    }

                    if !result.clarifyingQuestions.isEmpty {
                        Divider()
                        ForEach(result.clarifyingQuestions, id: \.self) { q in
                            Text("• \(q)")
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                        }
                        HStack(spacing: 8) {
                            Button("+5 г масла (варка/жарка)") {
                                addHiddenOil(grams: 5)
                            }
                            .font(.caption2.weight(.semibold))
                            .buttonStyle(.bordered)

                            Button("+25 г сметаны / соуса") {
                                addHiddenSauce(grams: 25)
                            }
                            .font(.caption2.weight(.semibold))
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }

            // Components editor
            ForEach(Array(result.components.enumerated()), id: \.element.id) { idx, comp in
                AtletCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(comp.name)
                                .font(.subheadline.weight(.bold))
                            Spacer()
                            Text("\(Int((comp.confidence * 100).rounded()))%")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.atletInfo.opacity(0.14))
                                .foregroundStyle(Color.atletInfo)
                                .clipShape(Capsule())
                            Button(role: .destructive) {
                                removeComponent(at: idx)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                            }
                        }

                        if !comp.alternatives.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    Text("Варианты:")
                                        .font(.caption2)
                                        .foregroundStyle(Color.atletTextSecondary)
                                    ForEach(comp.alternatives, id: \.self) { alt in
                                        Button(alt) {
                                            replaceComponentName(at: idx, with: alt)
                                        }
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.atletSecondarySurface)
                                        .clipShape(Capsule())
                                    }
                                }
                            }
                        }

                        HStack {
                            Picker("Готовка", selection: Binding(
                                get: { comp.cookingMethod },
                                set: { analysisResult?.components[idx].cookingMethod = $0 }
                            )) {
                                ForEach(CookingMethod.allCases) { m in
                                    Text(m.displayName).tag(m)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)

                            Spacer()

                            Stepper(
                                "\(Int(comp.grams.rounded())) г",
                                value: Binding(
                                    get: { analysisResult?.components[idx].grams ?? comp.grams },
                                    set: { analysisResult?.components[idx].grams = max(5, $0) }
                                ),
                                in: 5...1500,
                                step: 10
                            )
                            .font(.caption.weight(.bold).monospacedDigit())
                        }

                        Text("\(showCalories ? "\(Int(comp.kcal.rounded())) ккал • " : "")Б \(Int(comp.protein.rounded())) Ж \(Int(comp.fat.rounded())) У \(Int(comp.carbs.rounded()))")
                            .font(.caption2)
                            .foregroundStyle(Color.atletTextSecondary)
                    }
                }
            }

            HStack(spacing: 10) {
                AtletSecondaryButton(title: "Добавить продукт", systemImage: "plus.circle") {
                    showManualComponentSheet = true
                }
                AtletSecondaryButton(title: "Пересчитать фото", systemImage: "arrow.clockwise") {
                    Task { await runFoodPhotoAnalysis() }
                }
            }

            Toggle("Запомнить это блюдо для точного узнавания в будущем", isOn: $saveToPersonalMemory)
                .font(.caption)

            AtletPrimaryButton(title: "Сохранить в дневник питания", systemImage: "checkmark.circle.fill", tint: .atletSuccess) {
                saveRecognizedComponents(result)
            }
        }
    }

    // MARK: - Label OCR Mode

    private var labelOCRSection: some View {
        VStack(spacing: 14) {
            AtletCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Распознавание КБЖУ с упаковки (офлайн Apple Vision)")
                        .font(.subheadline.weight(.semibold))

                    HStack(spacing: 10) {
                        AtletPrimaryButton(title: "Снять этикетку", systemImage: "text.viewfinder") {
                            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                showCameraSheet = true
                            } else {
                                cameraUnavailableAlert = true
                            }
                        }
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Из галереи", systemImage: "photo")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.atletAccent)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                                .background(Color.atletAccent.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: AtletMetrics.buttonCornerRadius, style: .continuous))
                        }
                    }
                }
            }

            if let ocr = labelOCRResult {
                AtletCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(ocr.productTitleGuess)
                            .font(.headline)
                        if showCalories, let k = ocr.kcalPer100g {
                            LabeledContent("Калории / 100 г", value: "\(Int(k.rounded())) ккал")
                        }
                        LabeledContent("Белки / 100 г", value: "\(String(format: "%.1f", ocr.proteinPer100g ?? 0)) г")
                        LabeledContent("Жиры / 100 г", value: "\(String(format: "%.1f", ocr.fatPer100g ?? 0)) г")
                        LabeledContent("Углеводы / 100 г", value: "\(String(format: "%.1f", ocr.carbsPer100g ?? 0)) г")

                        HStack {
                            Text("Масса порции (г):")
                            Spacer()
                            TextField("100", value: $totalGramsInput, format: .number)
                                .keyboardType(.decimalPad)
                                .focused($isInputFocused)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                        }

                        AtletPrimaryButton(title: "Добавить продукт с этикетки", systemImage: "plus.circle.fill", tint: .atletSuccess) {
                            logOCRProduct(ocr)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Text Note Mode

    private var textMealSection: some View {
        AtletCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Опишите приём пищи обычным текстом")
                    .font(.headline)
                TextField("Например: 200г гречки и 150г куриной грудки, ложка оливкового масла", text: $textDescription, axis: .vertical)
                    .lineLimit(3...5)
                    .focused($isInputFocused)
                    .textFieldStyle(.roundedBorder)

                AtletPrimaryButton(title: "Рассчитать состав", systemImage: "wand.and.stars") {
                    let comps = FoodVisionEngine.parseMealTextDescription(textDescription, foods: foods, fallbackTotalGrams: totalGramsInput)
                    if !comps.isEmpty {
                        analysisResult = FoodAnalysisResult(
                            dishTitle: comps.map(\.name).prefix(2).joined(separator: " + "),
                            components: comps,
                            totalGrams: comps.reduce(0) { $0 + $1.grams },
                            imageQualityNote: nil,
                            uncertaintyNote: "Рассчитано по локальной базе продуктов РФ и вашим граммовкам.",
                            clarifyingQuestions: [],
                            modeUsed: .offline,
                            matchedFromPersonalMemory: false,
                            featurePrintData: nil,
                            colorSignature: []
                        )
                        HapticManager.shared.foodRecognized()
                    }
                }
                .disabled(textDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if let result = analysisResult, inputMode == .textNote {
                    analysisResultEditor(result)
                }
            }
        }
    }

    // MARK: - Actions

    private func runFoodPhotoAnalysis() async {
        guard let img = capturedImage else { return }
        isAnalyzing = true
        let token = KeychainStore.loadString(forKey: RemoteLLMClient.apiTokenKeychainKey)
        let res = await FoodVisionEngine.analyzeFoodPhoto(
            image: img,
            totalGrams: totalGramsInput,
            foods: foods,
            personalMemory: prefs.personalFoodMemory,
            mode: prefs.foodVisionMode,
            cloudConsent: prefs.foodVisionCloudConsent,
            backendURL: settingsList.first?.aiBackendURL ?? "",
            apiToken: token
        )
        withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
            analysisResult = res
            isAnalyzing = false
        }
        HapticManager.shared.foodRecognized()
    }

    private func runLabelOCR(on image: UIImage) async {
        isAnalyzing = true
        let ocr = await FoodVisionEngine.analyzeNutritionLabel(image: image)
        if let net = ocr.netWeightGrams, net >= 15 && net <= 1500 {
            totalGramsInput = net
        }
        withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
            labelOCRResult = ocr
            isAnalyzing = false
        }
        HapticManager.shared.foodRecognized()
    }

    private func rebalanceAfterWeightChange() {
        guard let result = analysisResult else { return }
        let rebalanced = FoodVisionEngine.distributeMass(components: result.components, totalGrams: totalGramsInput)
        analysisResult?.components = rebalanced
        analysisResult?.totalGrams = totalGramsInput
    }

    private func replaceComponentName(at idx: Int, with newName: String) {
        guard analysisResult?.components.indices.contains(idx) == true else { return }
        analysisResult?.components[idx].name = newName
        let matched = foods.first(where: { $0.name.localizedCaseInsensitiveContains(newName.split(separator: " ").first.map(String.init) ?? newName) })
        if let matched {
            analysisResult?.components[idx].foodKey = matched.key
            analysisResult?.components[idx].kcalPer100g = matched.kcalPer100g
            analysisResult?.components[idx].proteinPer100g = matched.proteinPer100g
            analysisResult?.components[idx].fatPer100g = matched.fatPer100g
            analysisResult?.components[idx].carbsPer100g = matched.carbsPer100g
            analysisResult?.components[idx].fiberPer100g = matched.fiberPer100g
        }
        HapticManager.shared.selection()
    }

    private func removeComponent(at idx: Int) {
        guard analysisResult?.components.indices.contains(idx) == true else { return }
        analysisResult?.components.remove(at: idx)
        HapticManager.shared.selection()
    }

    private func appendFoodComponent(_ food: FoodProductRecord, grams: Double) {
        let comp = RecognizedFoodComponent(
            name: food.name,
            foodKey: food.key,
            taxonomyId: nil,
            confidence: 1.0,
            grams: grams,
            areaFraction: 0.25,
            densityGPerCm3: 0.95,
            typicalHeightCm: 2.0,
            shapeFactor: 0.8,
            boundingBoxNormalized: CGRect(x: 0.25, y: 0.30, width: 0.4, height: 0.4),
            kcalPer100g: food.kcalPer100g,
            proteinPer100g: food.proteinPer100g,
            fatPer100g: food.fatPer100g,
            carbsPer100g: food.carbsPer100g,
            fiberPer100g: food.fiberPer100g,
            cookingMethod: .ready,
            alternatives: [],
            confusableWith: []
        )
        analysisResult?.components.append(comp)
    }

    private func addHiddenOil(grams: Double) {
        let oil = foods.first(where: { $0.name.lowercased().contains("оливков") || $0.name.lowercased().contains("подсолнеч") })
        let comp = RecognizedFoodComponent(
            name: oil?.name ?? "Растительное масло",
            foodKey: oil?.key,
            taxonomyId: nil,
            confidence: 1.0,
            grams: grams,
            areaFraction: 0.05,
            densityGPerCm3: 0.92,
            typicalHeightCm: 0.3,
            shapeFactor: 0.9,
            boundingBoxNormalized: CGRect(x: 0.4, y: 0.4, width: 0.2, height: 0.2),
            kcalPer100g: oil?.kcalPer100g ?? 899,
            proteinPer100g: 0,
            fatPer100g: oil?.fatPer100g ?? 99.9,
            carbsPer100g: 0,
            fiberPer100g: 0,
            cookingMethod: .ready,
            alternatives: [],
            confusableWith: [],
            isOilOrSauce: true
        )
        analysisResult?.components.append(comp)
        HapticManager.shared.selection()
    }

    private func addHiddenSauce(grams: Double) {
        let smetana = foods.first(where: { $0.name.lowercased().contains("сметана") })
        let comp = RecognizedFoodComponent(
            name: smetana?.name ?? "Сметана / соус",
            foodKey: smetana?.key,
            taxonomyId: nil,
            confidence: 1.0,
            grams: grams,
            areaFraction: 0.08,
            densityGPerCm3: 1.0,
            typicalHeightCm: 0.8,
            shapeFactor: 0.8,
            boundingBoxNormalized: CGRect(x: 0.35, y: 0.35, width: 0.25, height: 0.25),
            kcalPer100g: smetana?.kcalPer100g ?? 160,
            proteinPer100g: smetana?.proteinPer100g ?? 2.8,
            fatPer100g: smetana?.fatPer100g ?? 15,
            carbsPer100g: smetana?.carbsPer100g ?? 3.4,
            fiberPer100g: 0,
            cookingMethod: .ready,
            alternatives: [],
            confusableWith: [],
            isOilOrSauce: true
        )
        analysisResult?.components.append(comp)
        HapticManager.shared.selection()
    }

    private func saveRecognizedComponents(_ result: FoodAnalysisResult) {
        for comp in result.components {
            let entry = NutritionEntryRecord()
            entry.dateDayKey = dayKey
            entry.loggedAt = Date()
            entry.mealSlot = chosenMealSlot
            entry.itemName = comp.name
            entry.foodKey = comp.foodKey
            entry.grams = comp.grams
            entry.servings = comp.grams / 100.0
            entry.kcal = comp.kcal
            entry.protein = comp.protein
            entry.fat = comp.fat
            entry.carbs = comp.carbs
            entry.fiber = comp.fiber
            modelContext.insert(entry)
        }
        try? modelContext.save()

        if saveToPersonalMemory && !result.components.isEmpty {
            let totalM = max(1.0, result.components.reduce(0) { $0 + $1.grams })
            let memComps = result.components.map {
                PersonalFoodMemoryComponent(
                    name: $0.name,
                    foodKey: $0.foodKey,
                    proportion: $0.grams / totalM,
                    cookingMethod: $0.cookingMethod.rawValue
                )
            }
            prefs.rememberConfirmedDish(
                dishName: result.dishTitle,
                featurePrintData: result.featurePrintData,
                colorSignature: result.colorSignature,
                components: memComps
            )
        }

        HapticManager.shared.success()
        dismiss()
    }

    private func logOCRProduct(_ ocr: LabelOCRResult) {
        let factor = max(5, totalGramsInput) / 100.0
        let entry = NutritionEntryRecord()
        entry.dateDayKey = dayKey
        entry.loggedAt = Date()
        entry.mealSlot = chosenMealSlot
        entry.itemName = ocr.productTitleGuess
        entry.grams = max(5, totalGramsInput)
        entry.servings = factor
        entry.kcal = ((ocr.kcalPer100g ?? 0) * factor * 10).rounded() / 10
        entry.protein = ((ocr.proteinPer100g ?? 0) * factor * 10).rounded() / 10
        entry.fat = ((ocr.fatPer100g ?? 0) * factor * 10).rounded() / 10
        entry.carbs = ((ocr.carbsPer100g ?? 0) * factor * 10).rounded() / 10
        entry.fiber = ((ocr.fiberPer100g ?? 0) * factor * 10).rounded() / 10
        modelContext.insert(entry)
        try? modelContext.save()
        HapticManager.shared.success()
        dismiss()
    }
}

private struct NativeCameraPickerSheet: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onPicked: (UIImage) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: NativeCameraPickerSheet
        init(_ parent: NativeCameraPickerSheet) { self.parent = parent }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let img = info[.originalImage] as? UIImage {
                parent.onPicked(img)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

private struct AddComponentFromFoodsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let foods: [FoodProductRecord]
    let onSelect: (FoodProductRecord, Double) -> Void

    @State private var searchText = ""
    @State private var grams = 100.0

    private var filtered: [FoodProductRecord] {
        if searchText.isEmpty { return Array(foods.prefix(80)) }
        return foods.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text("Масса:")
                    Stepper("\(Int(grams)) г", value: $grams, in: 5...600, step: 15)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.atletSurface)

                List(filtered) { food in
                    Button {
                        onSelect(food, grams)
                        dismiss()
                    } label: {
                        HStack {
                            Text(food.name)
                                .foregroundStyle(Color.atletTextPrimary)
                            Spacer()
                            Text("\(Int(food.kcalPer100g)) ккал")
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                        }
                    }
                }
                .listStyle(.plain)
            }
            .searchable(text: $searchText, prompt: "Найти продукт")
            .navigationTitle("Добавить ингредиент")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}
