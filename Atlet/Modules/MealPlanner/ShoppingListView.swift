import SwiftData
import SwiftUI

struct ShoppingListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ShoppingListItemRecord.name) private var items: [ShoppingListItemRecord]

    @State private var newItemName = ""
    @State private var newItemGrams = "200"

    var body: some View {
        List {
            Section("Добавить вручную") {
                HStack {
                    TextField("Продукт", text: $newItemName)
                    TextField("г", text: $newItemGrams)
                        .keyboardType(.decimalPad)
                        .frame(width: 60)
                        .multilineTextAlignment(.trailing)
                    Button("Добавить") {
                        addManualItem()
                    }
                    .disabled(newItemName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            if items.isEmpty {
                Section {
                    Text("Список покупок пуст. Сформируйте рацион в разделе «План питания» и нажмите «В список покупок».")
                        .font(.subheadline)
                        .foregroundStyle(Color.atletTextSecondary)
                }
            } else {
                Section("Необходимо купить (\(items.filter { !$0.isChecked }.count))") {
                    ForEach(items) { item in
                        Button {
                            item.isChecked.toggle()
                            try? modelContext.save()
                            HapticManager.shared.selection()
                        } label: {
                            HStack {
                                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(item.isChecked ? Color.atletSuccess : Color.atletTextSecondary)
                                Text(item.name)
                                    .strikethrough(item.isChecked)
                                    .foregroundStyle(item.isChecked ? Color.atletTextSecondary : Color.atletTextPrimary)
                                Spacer()
                                if item.grams > 0 {
                                    Text("\(Int(item.grams.rounded())) \(item.unit)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(Color.atletTextSecondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            modelContext.delete(items[idx])
                        }
                        try? modelContext.save()
                    }
                }
            }
        }
        .navigationTitle("Список покупок")
        .toolbar {
            if !items.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Удалить купленные") {
                            for item in items where item.isChecked {
                                modelContext.delete(item)
                            }
                            try? modelContext.save()
                        }
                        Button("Очистить весь список", role: .destructive) {
                            for item in items {
                                modelContext.delete(item)
                            }
                            try? modelContext.save()
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
    }

    private func addManualItem() {
        let trimmed = newItemName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let record = ShoppingListItemRecord()
        record.name = trimmed
        record.grams = Double(newItemGrams.replacingOccurrences(of: ",", with: ".")) ?? 0
        modelContext.insert(record)
        try? modelContext.save()
        newItemName = ""
    }
}
