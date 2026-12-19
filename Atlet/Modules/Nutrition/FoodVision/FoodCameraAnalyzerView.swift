import AVFoundation
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct FoodCameraAnalyzerView: View {
    enum InputMode: String, CaseIterable, Identifiable {
        case platePhoto = "Блюдо"
        case labelOCR = "Этикетка"
        case textNote = "Текст"
        var id: String { rawValue }
    }

    private enum Sheet: Identifiable {
        case camera, product(UUID?), weight(UUID?, Double)
        var id: String {
            switch self {
            case .camera: return "camera"
            case .product: return "product"
            case .weight: return "weight"
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var foods: [FoodProductRecord]
    @Query private var profiles: [UserProfile]
    @Query private var settingsList: [UserSettingsRecord]
    @State private var prefs = AppPreferencesStore.shared
    @State private var mode: InputMode = .platePhoto
    @State private var meal: MealSlot
    @State private var picker: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var sheet: Sheet?
    @State private var text = ""
    @State private var result: FoodAnalysisResult?
    @State private var label: LabelDraft?
    @State private var remember = true
    @State private var busy = false
    @State private var saving = false
    @State private var message: String?
    @State private var analysis: Task<Void, Never>?
    @State private var requestID = UUID()
    @FocusState private var textFocused: Bool

    let dayKey: String
    private var catalog: FoodCatalog { FoodCatalog(foods: foods) }
    private var endpoint: String { settingsList.first?.aiBackendURL ?? "" }
    private var networkEnabled: Bool {
        prefs.foodVisionMode != .offline && prefs.foodVisionCloudConsent && FoodCloudClient.endpoint(endpoint) != nil
    }
    private var showCalories: Bool {
        profiles.first?.isMinor == false && (settingsList.first?.showCaloriesForAdult ?? true)
    }
    private var canSave: Bool {
        !saving && !busy && (mode == .labelOCR ? label?.values != nil : result?.canLog == true)
    }

    init(mealSlot: MealSlot = .lunch, dayKey: String = NutritionCalculator.dayKey()) {
        self.dayKey = dayKey
        _meal = State(initialValue: mealSlot)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Picker("Способ ввода", selection: $mode) {
                        ForEach(InputMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if mode == .textNote {
                        textEntry
                    } else {
                        FoodScanInput(image: image, labelMode: mode == .labelOCR, isBusy: busy,
                                      networkEnabled: networkEnabled, picker: $picker, camera: openCamera)
                    }
                    if busy && image == nil { ProgressView("Открываем фото…") }
                    if mode == .labelOCR, let draft = Binding($label) {
                        NutritionLabelEditor(draft: draft, showCalories: showCalories)
                    } else if let result {
                        review(result)
                    }
                }
                .padding(AtletMetrics.screenPadding)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.atletBackground)
            .navigationTitle("Добавить еду")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { cancelRequest(); dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Приём пищи", selection: $meal) {
                            ForEach(MealSlot.allCases) { Text($0.displayName).tag($0) }
                        }
                    } label: {
                        Text(meal.displayName).font(.subheadline.bold()) + Text(" ") + Text(Image(systemName: "chevron.down"))
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") {
                        textFocused = false
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if label != nil || result?.components.isEmpty == false {
                    AtletPrimaryButton(title: "В дневник · " + meal.displayName, systemImage: "checkmark",
                                       isDisabled: !canSave, action: save)
                        .accessibilityIdentifier("scan.save")
                        .padding(.horizontal).padding(.vertical, 10).background(.regularMaterial)
                }
            }
            .sheet(item: $sheet) { selected in
                switch selected {
                case .camera:
                    NativeCameraPickerSheet { process(camera: $0) }.ignoresSafeArea()
                case .product(let id):
                    ScanProductSearch(replacing: id != nil, showCalories: showCalories) { food in
                        if let id, let row = result?.components.first(where: { $0.id == id }) {
                            result?.change(id, to: [food.component(grams: row.grams)])
                        } else {
                            result?.add(food.component(grams: food.serving))
                        }
                    }
                case .weight(let id, let grams):
                    ScanPortionSheet(title: id == nil ? "Вес всей порции" : "Вес продукта", grams: grams) { number in
                        if let id, var row = result?.components.first(where: { $0.id == id }) {
                            row.grams = number
                            result?.change(id, to: [row])
                        } else {
                            result?.setWeight(number)
                        }
                    }
                }
            }
            .onChange(of: mode) { _, _ in clear() }
            .onChange(of: picker) { _, item in
                guard let item else { return }
                picker = nil
                process(item: item)
            }
            .alert("Добавление еды", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("ОК") {}
            } message: { Text(message ?? "") }
            .onDisappear { cancelRequest() }
        }
    }

    private var textEntry: some View {
        AtletCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("Что вы съели?").font(.title3.bold())
                TextField("Гречка 150 г, куриная грудка 120 г", text: $text, axis: .vertical)
                    .lineLimit(2...6)
                    .focused($textFocused)
                    .onChange(of: text) { _, _ in result = nil }
                AtletPrimaryButton(title: "Найти продукты", systemImage: "magnifyingglass",
                                   isDisabled: text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                    textFocused = false
                    let rows = FoodVisionEngine.parseMealTextDescription(text, foods: foods)
                    var draft = FoodVisionEngine.emptyResult(grams: 0, note: "Проверьте продукты и порции.")
                    rows.forEach { draft.add($0) }
                    result = draft
                }
            }
        }
    }

    @ViewBuilder
    private func review(_ value: FoodAnalysisResult) -> some View {
        if value.components.isEmpty {
            InlineBannerView(kind: .info, title: value.isPackage ? "Похоже на упаковку" : "Уточните состав",
                             message: value.imageQualityNote ?? value.uncertaintyNote)
            if value.isPackage {
                AtletSecondaryButton(title: "Сканировать этикетку", systemImage: "text.viewfinder") {
                    mode = .labelOCR
                }
            }
        } else {
            summary(value)
            let available = catalog
            ForEach(value.components) { component in
                productRow(component, available: available)
            }
            if !value.canLog {
                Text("Замените нераспознанные позиции продуктами из базы или удалите их.")
                    .font(.footnote).foregroundStyle(Color.atletWarning)
            }
        }
        AtletSecondaryButton(title: "Добавить продукт", systemImage: "plus") { sheet = .product(nil) }
        if !value.components.isEmpty {
            HStack {
                Button("Масло +5 г") { add("olive_oil", grams: 5) }
                Button("Сметана +25 г") { add("smetana_15", grams: 25) }
            }
            .font(.footnote.bold()).buttonStyle(.bordered)
            if mode == .platePhoto && value.featurePrintData != nil {
                Toggle(isOn: $remember) {
                    Text("Запомнить блюдо").font(.subheadline.bold())
                    Text("На iPhone останутся состав и признаки снимка. Само фото не сохраняется.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .tint(Color.atletAccent)
            }
        }
    }

    private func summary(_ value: FoodAnalysisResult) -> some View {
        AtletCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(value.matchedFromPersonalMemory ? "Из ваших блюд" : (value.modeUsed == .hybrid ? "Сервер" : "Порция"),
                          systemImage: value.matchedFromPersonalMemory ? "bookmark.fill" : "fork.knife")
                        .font(.subheadline.bold())
                    Spacer()
                    Button {
                        sheet = .weight(nil, value.totalWeight)
                    } label: {
                        Label(LabelDraft.number(value.totalWeight) + " г", systemImage: "pencil")
                            .font(.subheadline.bold()).monospacedDigit().padding(.vertical, 8)
                    }
                    .accessibilityLabel("Вес всей порции, " + LabelDraft.number(value.totalWeight) + " граммов")
                }
                if value.canLog {
                    if showCalories {
                        Text("≈ \(Int(value.totalKcal.rounded())) ккал")
                            .font(.system(.title, design: .rounded).weight(.bold)).monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    Text("Б \(Int(value.totalProtein.rounded())) г   ·   Ж \(Int(value.totalFat.rounded())) г   ·   У \(Int(value.totalCarbs.rounded())) г")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                }
                Text(value.uncertaintyNote).font(.footnote).foregroundStyle(.secondary)
                ForEach(value.clarifyingQuestions.indices, id: \.self) { i in
                    Text(value.clarifyingQuestions[i]).font(.footnote)
                }
            }
        }
    }

    private func productRow(_ row: RecognizedFoodComponent, available: FoodCatalog) -> some View {
        AtletCard {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.name).font(.headline)
                    Spacer()
                    Button(role: .destructive) { result?.change(row.id, to: []) } label: {
                        Image(systemName: "trash").frame(width: 36, height: 36)
                    }
                    .accessibilityLabel("Удалить " + row.name)
                }
                if row.foodKey == nil && row.taxonomyId == nil {
                    Text("Совпадение не найдено").font(.caption.bold()).foregroundStyle(Color.atletWarning)
                }
                HStack {
                    Button { sheet = .weight(row.id, row.grams) } label: {
                        Label(LabelDraft.number(row.grams) + " г", systemImage: "scalemass")
                    }
                    Spacer()
                    Button("Заменить") { sheet = .product(row.id) }
                }
                .buttonStyle(.bordered).font(.subheadline.weight(.semibold))
                if let id = row.taxonomyId, let ingredients = available.dishes[id]?.components {
                    Text(ingredients.map(\.nameRu).joined(separator: ", "))
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("Изменить состав") {
                        let parts = available.ingredientList(for: id, grams: row.grams)
                        if !parts.isEmpty { result?.change(row.id, to: parts) }
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.vertical, 4)
                }
                if !row.alternatives.isEmpty {
                    Divider()
                    Text("Возможно, это").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(row.alternatives, id: \.self) { id in
                                if let alternative = available.dishes[id] {
                                    Button(alternative.nameRu) {
                                        let next = [row.taxonomyId].compactMap { $0 } + row.alternatives
                                        if let replacement = available.dish(id, grams: row.grams, alternatives: next) {
                                            result?.change(row.id, to: [replacement])
                                            HapticManager.shared.selection()
                                        }
                                    }
                                    .font(.footnote.bold()).buttonStyle(.bordered).buttonBorderShape(.capsule)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func add(_ key: String, grams: Double) {
        guard let food = catalog.products[key] else { return }
        result?.add(food.component(grams: grams))
        HapticManager.shared.selection()
    }

    private func openCamera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            message = "Камера недоступна. Можно выбрать фото из галереи."
            return
        }
        Task {
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            if allowed { sheet = .camera }
            else { message = "Разрешите камеру в настройках iPhone или выберите фото из галереи." }
        }
    }

    private func cancelRequest() {
        requestID = UUID()
        analysis?.cancel()
        analysis = nil
        busy = false
    }

    private func clear() {
        cancelRequest()
        result = nil
        label = nil
        image = nil
        picker = nil
    }

    private func process(item: PhotosPickerItem? = nil, camera: UIImage? = nil) {
        clear()
        let id = requestID
        busy = true
        analysis = Task { @MainActor in
            defer { if requestID == id { busy = false } }
            do {
                let loaded: UIImage?
                if let camera {
                    loaded = await FoodVisionEngine.normalizedPhoto(camera)
                } else if let data = try await item?.loadTransferable(type: Data.self) {
                    loaded = await FoodVisionEngine.readPhoto(data)
                } else {
                    loaded = nil
                }
                try Task.checkCancellation()
                guard let loaded, id == requestID else { throw CocoaError(.fileReadCorruptFile) }
                image = loaded
                if mode == .labelOCR {
                    let ocr = try await FoodVisionEngine.analyzeNutritionLabel(image: loaded)
                    guard id == requestID, !Task.isCancelled else { return }
                    var draft = LabelDraft(ocr)
                    if !showCalories { draft.kcal = "" }
                    label = draft
                    if !ocr.hasMacros { message = "Цифры не удалось прочитать. Снимите этикетку ближе или заполните поля вручную." }
                } else {
                    let output = try await FoodVisionEngine.analyzeFoodPhoto(
                        image: loaded, totalGrams: 300, catalog: catalog, personalMemory: prefs.personalFoodMemory,
                        mode: prefs.foodVisionMode, cloudConsent: networkEnabled, backendURL: endpoint,
                        apiToken: networkEnabled ? KeychainStore.loadString(forKey: RemoteLLMClient.apiTokenKeychainKey) : nil
                    )
                    guard id == requestID, !Task.isCancelled else { return }
                    result = output
                    if output.components.isEmpty { return }
                }
                HapticManager.shared.foodRecognized()
            } catch {
                guard id == requestID, !Task.isCancelled else { return }
                message = "Не получилось прочитать снимок. Повторите попытку или введите еду текстом."
            }
        }
    }

    private func save() {
        guard canSave else { return }
        let entries: [NutritionEntryRecord]
        if let entry = label?.entry(dayKey: dayKey, slot: meal) {
            entries = [entry]
        } else {
            entries = result?.makeEntries(dayKey: dayKey, slot: meal) ?? []
        }
        guard !entries.isEmpty else { return }
        saving = true
        do {
            try context.transaction {
                for entry in entries { context.insert(entry) }
            }
        } catch {
            saving = false
            message = "Запись не сохранена. Проверьте свободное место и повторите попытку."
            return
        }
        if remember, mode == .platePhoto, let result, let signature = result.featurePrintData {
            prefs.rememberConfirmedDish(dishName: result.dishTitle, featurePrintData: signature,
                                        colorSignature: [], components: result.memoryComponents)
        }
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
