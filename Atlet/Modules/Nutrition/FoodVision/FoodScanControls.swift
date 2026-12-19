import PhotosUI
import SwiftData
import SwiftUI

struct DishViewfinder: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let d = min(rect.width, rect.height) * 0.12
        for (x, dx) in [(rect.minX, d), (rect.maxX, -d)] {
            for (y, dy) in [(rect.minY, d), (rect.maxY, -d)] {
                p.move(to: CGPoint(x: x + dx, y: y))
                p.addLine(to: CGPoint(x: x + dx * 0.45, y: y))
                p.addQuadCurve(to: CGPoint(x: x, y: y + dy * 0.45), control: CGPoint(x: x, y: y))
                p.addLine(to: CGPoint(x: x, y: y + dy))
            }
        }
        return p
    }
}

struct FoodScanInput: View {
    let image: UIImage?
    let labelMode: Bool
    let isBusy: Bool
    let networkEnabled: Bool
    @Binding var picker: PhotosPickerItem?
    let camera: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Color.black
                .frame(height: image == nil ? 222 : 205)
                .overlay {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFit()
                    } else if labelMode {
                        Image(systemName: "text.viewfinder")
                            .font(.system(size: 80, weight: .light))
                            .foregroundStyle(.white.opacity(0.8))
                            .offset(y: -28)
                    } else {
                        RetinaBundleImage(relativePath: "recipes/dish_salmon_avocado_salad.jpg", maxPixelSize: 900)
                    }
                }
                .clipped()
                .overlay {
                    if image == nil {
                        LinearGradient(colors: [.black.opacity(0.18), .clear, .black.opacity(0.85)],
                                       startPoint: .top, endPoint: .bottom)
                        DishViewfinder()
                            .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .padding(20)
                        VStack {
                            Spacer()
                            Text(labelMode ? "Таблица пищевой ценности" : "Снимите блюдо сверху")
                                .font(.headline)
                            Text(labelMode ? "Название, цифры и размер порции" : "Поместите тарелку целиком в кадр")
                                .font(.caption)
                        }
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(27)
                    } else if isBusy {
                        ZStack {
                            Color.black.opacity(0.43)
                            VStack(spacing: 12) {
                                ProgressView().tint(.white).controlSize(.large)
                                Text(labelMode ? "Читаем этикетку…" : "Ищем похожие блюда…")
                                    .font(.subheadline.bold()).foregroundStyle(.white)
                            }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            HStack(spacing: 10) {
                AtletPrimaryButton(title: "Камера", systemImage: "camera.fill", action: camera)
                    .accessibilityIdentifier("scan.camera")
                PhotosPicker(selection: $picker, matching: .images) {
                    Label("Галерея", systemImage: "photo.on.rectangle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.atletTextPrimary)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color.atletSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(LiquidGlassButtonStyle())
                .accessibilityIdentifier("scan.gallery")
            }

            Label(networkEnabled && !labelMode ? "Разрешена проверка на вашем сервере" : "Фото остаётся на iPhone",
                  systemImage: networkEnabled && !labelMode ? "icloud" : "lock.fill")
                .font(.caption)
                .foregroundStyle(Color.atletTextSecondary)
        }
    }
}

struct ScanPortionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let apply: (Double) -> Void
    @State private var amount: String
    @FocusState private var focused: Bool

    init(title: String, grams: Double, apply: @escaping (Double) -> Void) {
        self.title = title
        self.apply = apply
        _amount = State(initialValue: LabelDraft.number(grams))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                HStack(alignment: .firstTextBaseline) {
                    TextField("0", text: $amount)
                        .multilineTextAlignment(.trailing)
                        .focused($focused)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                        .frame(width: 190)
                        .accessibilityLabel("Масса в граммах")
                    Text("г").font(.title.weight(.medium)).foregroundStyle(.secondary)
                }
                HStack {
                    ForEach([50, 100, 200, 350, 500], id: \.self) { preset in
                        Button("\(preset)") { amount = String(preset) }
                            .buttonStyle(.bordered)
                            .font(.subheadline.bold())
                    }
                }
                let number = LabelDraft.decimal(amount) ?? 0
                AtletPrimaryButton(title: "Применить", isDisabled: !(0.1...10000).contains(number)) {
                    apply((number * 10).rounded() / 10)
                    dismiss()
                }
            }
            .padding()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
            .onAppear { focused = true }
        }
        .presentationDetents([.height(305), .large])
    }
}

struct ScanProductSearch: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \FoodProductRecord.name) private var foods: [FoodProductRecord]
    let replacing: Bool
    let showCalories: Bool
    let pick: (FoodSnapshot) -> Void
    @State private var search = ""

    private var results: [FoodProductRecord] {
        let query = FoodCatalog.words(search)
        if query.isEmpty { return search.isEmpty ? foods : foods.filter { $0.name.localizedCaseInsensitiveContains(search) } }
        return foods.filter { food in
            let name = food.name.lowercased().replacingOccurrences(of: "ё", with: "е")
            return query.allSatisfy { name.contains($0) }
        }
    }

    var body: some View {
        NavigationStack {
            List(results) { food in
                Button {
                    pick(FoodSnapshot(food))
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(food.name).font(.body.weight(.medium)).foregroundStyle(.primary)
                            Text(showCalories ? "\(Int(food.kcalPer100g.rounded())) ккал на 100 г" : food.category)
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: replacing ? "arrow.triangle.2.circlepath" : "plus.circle.fill")
                            .foregroundStyle(Color.atletAccent)
                    }
                }
                .buttonStyle(.plain)
            }
            .overlay { if results.isEmpty { ContentUnavailableView.search(text: search) } }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Название продукта")
            .navigationTitle(replacing ? "Заменить продукт" : "Добавить продукт")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
        }
    }
}

struct NutritionLabelEditor: View {
    @Binding var draft: LabelDraft
    let showCalories: Bool

    var body: some View {
        AtletCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Проверьте этикетку").font(.headline)
                Text("Укажите значения из одного столбца. Если продукта в порции меньше, измените «Съедено».")
                    .font(.caption).foregroundStyle(.secondary)
                TextField("Название продукта", text: $draft.name)
                    .font(.body.weight(.semibold))
                    .textFieldStyle(.roundedBorder)
                field("Данные на", "г", $draft.reference)
                Divider()
                field("Белки", "г", $draft.protein)
                field("Жиры", "г", $draft.fat)
                field("Углеводы", "г", $draft.carbs)
                field("Клетчатка", "г", $draft.fiber)
                if showCalories { field("Энергия", "ккал", $draft.kcal) }
                Divider()
                field("Съедено", "г", $draft.portion)
                if let values = draft.values {
                    if showCalories {
                        Text("В порции ≈ \(Int((values.energy * values.amount / values.base).rounded())) ккал")
                            .font(.subheadline.bold()).foregroundStyle(Color.atletAccent)
                        if draft.kcal.isEmpty {
                            Text("Энергия рассчитана по БЖУ.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Text("Проверьте массу, БЖУ и единицы. Если значение равно нулю, введите 0.")
                        .font(.caption).foregroundStyle(Color.atletWarning)
                }
                if !draft.rawText.isEmpty {
                    DisclosureGroup("Текст с этикетки") {
                        Text(draft.rawText).font(.footnote).textSelection(.enabled)
                    }
                    .font(.subheadline)
                }
            }
        }
    }

    private func field(_ title: String, _ unit: String, _ text: Binding<String>) -> some View {
        HStack {
            Text(title).font(.subheadline)
            Spacer()
            TextField("—", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .textFieldStyle(.roundedBorder)
                .frame(width: 100)
                .accessibilityLabel(title)
            Text(unit).font(.caption).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
        }
    }
}
