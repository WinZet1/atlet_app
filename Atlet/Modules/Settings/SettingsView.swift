import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [UserSettingsRecord]
    @Query private var profiles: [UserProfile]
    @Query private var programs: [WorkoutProgramRecord]

    @State private var prefs = AppPreferencesStore.shared
    @State private var apiTokenInput = ""
    @State private var backupDocument: AtletJSONDocument?
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var showTransferImportAlert = false
    @State private var transferCodeInput = ""
    @State private var exportedTransferCode = ""
    @State private var showDeleteConfirm = false
    @State private var statusMessage: String?

    private var settings: UserSettingsRecord {
        if let first = settingsList.first { return first }
        let created = UserSettingsRecord()
        modelContext.insert(created)
        return created
    }

    private var profile: UserProfile? { profiles.first }
    private var activeProgram: WorkoutProgramRecord? { programs.first(where: \.isActive) }

    var body: some View {
        Form {
            Section("Оформление и отклик") {
                Picker("Тема интерфейса", selection: Binding(
                    get: { settings.themeMode },
                    set: {
                        settings.themeMode = $0
                        try? modelContext.save()
                        HapticManager.shared.selection()
                    }
                )) {
                    ForEach(AppThemeMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }

                Toggle("Тактильная отдача (Taptic Engine)", isOn: Binding(
                    get: { prefs.enableHaptics },
                    set: { newVal in
                        prefs.enableHaptics = newVal
                        if newVal { HapticManager.shared.success() }
                    }
                ))
            }

            Section("Фото еды") {
                Picker("Режим анализа фото", selection: Binding(
                    get: { prefs.foodVisionMode },
                    set: { prefs.foodVisionMode = $0 }
                )) {
                    ForEach(FoodVisionMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                Text(prefs.foodVisionMode.shortDescription)
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)

                if prefs.foodVisionMode != .offline {
                    if let host = FoodCloudClient.endpoint(settings.aiBackendURL)?.host {
                        Toggle("Разрешить отправку фото на " + host, isOn: Binding(
                            get: { prefs.foodVisionCloudConsent },
                            set: { prefs.foodVisionCloudConsent = $0 }
                        ))
                    } else {
                        Text("Анализ работает на iPhone. Для уточнения через сервер введите его HTTPS-адрес ниже.")
                            .font(.caption)
                            .foregroundStyle(Color.atletTextSecondary)
                    }
                }

                if !prefs.personalFoodMemory.isEmpty {
                    LabeledContent("Запомненных блюд", value: "\(prefs.personalFoodMemory.count)")
                    Button("Очистить персональную память блюд", role: .destructive) {
                        prefs.personalFoodMemory.removeAll()
                        statusMessage = "Персональная память распознавания очищена."
                    }
                }
            }

            Section("Прогрессия весов") {
                Picker("Алгоритм прогрессии", selection: Binding(
                    get: { settings.progressionMode },
                    set: {
                        settings.progressionMode = $0
                        try? modelContext.save()
                    }
                )) {
                    ForEach(ProgressionMode.allCases) { m in
                        Text(m.displayName).tag(m)
                    }
                }

                if settings.progressionMode == .customStep {
                    Stepper("Свой шаг веса: \(ProgressionAnalyzer.formatWeight(settings.customWeightStepKg)) кг", value: Binding(
                        get: { settings.customWeightStepKg },
                        set: {
                            settings.customWeightStepKg = $0
                            try? modelContext.save()
                        }
                    ), in: 0.5...10.0, step: 0.5)
                }
            }

            if !(profile?.isMinor ?? false) {
                Section("Питание (18+)") {
                    Toggle("Отображать расчёт калорий", isOn: Binding(
                        get: { settings.showCaloriesForAdult },
                        set: {
                            settings.showCaloriesForAdult = $0
                            try? modelContext.save()
                        }
                    ))
                }
            }

            Section("Уведомления (локальные)") {
                reminderToggle("Напоминания о тренировке", isOn: Binding(
                    get: { settings.enableWorkoutReminders },
                    set: { settings.enableWorkoutReminders = $0; syncReminders() }
                ))
                reminderToggle("Окончание таймера отдыха", isOn: Binding(
                    get: { settings.enableRestTimerNotifications },
                    set: { settings.enableRestTimerNotifications = $0; syncReminders() }
                ))
                reminderToggle("Начало недели тренировочного цикла", isOn: Binding(
                    get: { settings.enableCycleNotifications },
                    set: { settings.enableCycleNotifications = $0; syncReminders() }
                ))
                reminderToggle("Запланированная разгрузочная неделя", isOn: Binding(
                    get: { settings.enableDeloadNotifications },
                    set: { settings.enableDeloadNotifications = $0; syncReminders() }
                ))
                reminderToggle("Напоминания о приёмах пищи", isOn: Binding(
                    get: { settings.enableMealReminders },
                    set: { settings.enableMealReminders = $0; syncReminders() }
                ))
                reminderToggle("Напоминания о восстановлении", isOn: Binding(
                    get: { settings.enableRecoveryReminders },
                    set: { settings.enableRecoveryReminders = $0; syncReminders() }
                ))
            }

            Section("Apple Health и облачная синхронизация") {
                #if FULL_CAPABILITIES
                Toggle("Синхронизация с Apple Health", isOn: Binding(
                    get: { settings.healthKitEnabled },
                    set: { newVal in
                        settings.healthKitEnabled = newVal
                        try? modelContext.save()
                        if newVal {
                            Task { _ = await HealthServiceProvider.makeService().requestPermissions() }
                        }
                    }
                ))
                Text("Сборка с расширенными возможностями: HealthKit, WidgetKit, Live Activities.")
                    .font(.caption)
                    .foregroundStyle(Color.atletTextSecondary)
                #else
                Label("Совместимо с бесплатной подписью (Sideloadly / AltStore)", systemImage: "checkmark.shield.fill")
                    .font(.caption)
                    .foregroundStyle(Color.atletSuccess)
                Text("Платные права (HealthKit, CloudKit) исключены из основной сборки, чтобы приложение свободно устанавливалось с бесплатным Apple ID и сохраняло данные при обновлении.")
                    .font(.caption2)
                    .foregroundStyle(Color.atletTextSecondary)
                #endif
            }

            Section("ИИ-помощник и конфиденциальность") {
                Toggle("Анализ моих тренировок в ИИ-чате", isOn: Binding(
                    get: { settings.shareTrainingDataWithAI },
                    set: {
                        settings.shareTrainingDataWithAI = $0
                        try? modelContext.save()
                    }
                ))

                TextField("HTTPS-адрес внешнего ИИ-сервера (опц.)", text: Binding(
                    get: { settings.aiBackendURL },
                    set: {
                        if settings.aiBackendURL != $0 { prefs.foodVisionCloudConsent = false }
                        settings.aiBackendURL = $0
                        try? modelContext.save()
                    }
                ))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                SecureField("Токен сервера (хранится в Keychain)", text: $apiTokenInput)
                Button("Сохранить токен в Keychain") {
                    KeychainStore.saveString(apiTokenInput, forKey: RemoteLLMClient.apiTokenKeychainKey)
                    apiTokenInput = ""
                    statusMessage = "Токен безопасно сохранён в Keychain."
                }
            }

            Section("Резервное копирование и перенос") {
                Button {
                    do {
                        let data = try BackupService.exportBackupData(context: modelContext)
                        backupDocument = AtletJSONDocument(data: data)
                        showExporter = true
                    } catch {
                        statusMessage = "Ошибка создания резервной копии."
                    }
                } label: {
                    Label("Экспортировать резервную копию (JSON)", systemImage: "square.and.arrow.up")
                }

                Button {
                    showImporter = true
                } label: {
                    Label("Восстановить из файла (JSON)", systemImage: "square.and.arrow.down")
                }

                Button {
                    if let code = try? BackupService.exportTransferCode(context: modelContext) {
                        exportedTransferCode = code
                        UIPasteboard.general.string = code
                        statusMessage = "Код переноса скопирован в буфер обмена."
                        HapticManager.shared.success()
                    }
                } label: {
                    Label("Скопировать код переноса (ATLET1G)", systemImage: "doc.on.clipboard")
                }

                if !exportedTransferCode.isEmpty {
                    ShareLink(item: exportedTransferCode) {
                        Label("Отправить код через «Поделиться»", systemImage: "square.and.arrow.up.on.square")
                    }
                }

                Button {
                    transferCodeInput = UIPasteboard.general.string ?? ""
                    showTransferImportAlert = true
                } label: {
                    Label("Импортировать по коду переноса", systemImage: "arrow.down.doc")
                }

                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Label("Удалить все пользовательские данные", systemImage: "trash.fill")
                }
            }

            if let statusMessage {
                Section {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(Color.atletSuccess)
                }
            }

            Section("Источники и лицензии") {
                Text(OpenFoodFactsClient.attributionText)
                    .font(.caption2)
                    .foregroundStyle(Color.atletTextSecondary)
                Text("Bundle ID: com.atlet.fitness • Версия 2.0.0")
                    .font(.caption2)
                    .foregroundStyle(Color.atletTextSecondary)
            }
        }
        .navigationTitle("Настройки")
        .fileExporter(
            isPresented: $showExporter,
            document: backupDocument,
            contentType: .json,
            defaultFilename: "Atlet-Backup-\(NutritionCalculator.dayKey()).json"
        ) { result in
            if case .success = result {
                statusMessage = "Резервная копия успешно экспортирована."
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                if url.startAccessingSecurityScopedResource() {
                    defer { url.stopAccessingSecurityScopedResource() }
                    if let data = try? Data(contentsOf: url) {
                        do {
                            try BackupService.importBackupData(data, context: modelContext)
                            statusMessage = "Данные успешно восстановлены из резервной копии."
                            HapticManager.shared.success()
                        } catch {
                            statusMessage = "Некорректный файл резервной копии."
                        }
                    }
                }
            case .failure:
                statusMessage = "Восстановление отменено."
            }
        }
        .alert("Импорт по коду переноса", isPresented: $showTransferImportAlert) {
            TextField("Вставьте код ATLET1G:... или ATLET1J:...", text: $transferCodeInput)
            Button("Отмена", role: .cancel) {}
            Button("Восстановить") {
                do {
                    try BackupService.importTransferCode(transferCodeInput, context: modelContext)
                    statusMessage = "Данные успешно перенесены!"
                    HapticManager.shared.success()
                } catch {
                    statusMessage = "Неверный или повреждённый код переноса."
                    HapticManager.shared.actionError()
                }
            }
        } message: {
            Text("Вставьте код резервной копии, созданный ранее в «Атлет».")
        }
        .alert("Удалить все данные?", isPresented: $showDeleteConfirm) {
            Button("Отмена", role: .cancel) {}
            Button("Удалить безвозвратно", role: .destructive) {
                try? BackupService.deleteAllUserData(context: modelContext)
                KeychainStore.deleteValue(forKey: RemoteLLMClient.apiTokenKeychainKey)
                statusMessage = "Все пользовательские данные удалены."
            }
        } message: {
            Text("История тренировок, дневник питания, профиль и созданные программы будут полностью удалены с устройства.")
        }
    }

    private func reminderToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
    }

    private func syncReminders() {
        settings.updatedAt = Date()
        try? modelContext.save()
        Task {
            await NotificationManager.shared.syncAllReminders(
                settings: settings,
                profile: profile,
                activeProgram: activeProgram
            )
        }
    }
}
