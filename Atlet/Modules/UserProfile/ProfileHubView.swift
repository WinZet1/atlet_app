import SwiftData
import SwiftUI

struct ProfileHubView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @Query private var sessions: [WorkoutSessionRecord]
    @Query private var personalRecords: [PersonalRecordEntity]

    @State private var prefs = AppPreferencesStore.shared
    @State private var slotNameInput = ""
    @State private var showSaveSlotAlert = false
    @State private var statusMessage: String?

    private var profile: UserProfile { profiles.first ?? UserProfile() }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.atletAccent.opacity(0.16))
                                .frame(width: 58, height: 58)
                            Text(String(profile.name.prefix(1)).uppercased())
                                .font(.title2.weight(.bold))
                                .foregroundStyle(Color.atletAccent)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(profile.name)
                                .font(.title3.weight(.bold))
                            Text("\(profile.age) лет • \(Int(profile.heightCm)) см • \(Int(profile.weightKg)) кг")
                                .font(.caption)
                                .foregroundStyle(Color.atletTextSecondary)
                            Text(profile.primaryGoal.displayName)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.atletAccent)
                        }
                    }
                    .padding(.vertical, 4)

                    NavigationLink {
                        EditProfileView(profile: profile)
                    } label: {
                        Label("Редактировать параметры", systemImage: "slider.horizontal.3")
                    }
                }

                Section("Профили и защита прогресса") {
                    Button {
                        slotNameInput = "\(profile.name) (\(sessions.count) трен.)"
                        showSaveSlotAlert = true
                    } label: {
                        Label("Сохранить снимок профиля", systemImage: "person.badge.shield.checkmark.fill")
                    }

                    ForEach(prefs.savedProfileBackups) { slot in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(slot.label)
                                    .font(.subheadline.weight(.semibold))
                                Text("\(slot.goalSummary) • \(slot.updatedAt.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption2)
                                    .foregroundStyle(Color.atletTextSecondary)
                            }
                            Spacer()
                            Button("Загрузить") {
                                if (try? BackupService.importBackupData(slot.backupPayloadData, context: modelContext)) != nil {
                                    HapticManager.shared.success()
                                    statusMessage = "Профиль «\(slot.label)» восстановлен."
                                }
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.atletAccent)
                        }
                    }
                    .onDelete { offsets in
                        prefs.savedProfileBackups.remove(atOffsets: offsets)
                    }
                }

                if let statusMessage {
                    Section {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundStyle(Color.atletSuccess)
                    }
                }

                Section("Тренировочные сервисы") {
                    NavigationLink {
                        AIAssistantView()
                    } label: {
                        Label("ИИ-помощник (консультант)", systemImage: "sparkles")
                    }
                    NavigationLink {
                        KnowledgeBaseView()
                    } label: {
                        Label("База знаний и статьи", systemImage: "books.vertical.fill")
                    }
                    NavigationLink {
                        ExerciseLibraryView()
                    } label: {
                        Label("Библиотека упражнений", systemImage: "dumbbell.fill")
                    }
                }

                Section("Сводка") {
                    LabeledContent("Завершённых тренировок", value: "\(sessions.count)")
                    LabeledContent("Личных рекордов", value: "\(personalRecords.count)")
                    LabeledContent("Уровень", value: profile.experienceLevel.displayName)
                }

                Section("Система и данные") {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("Настройки, Taptic Engine и копия", systemImage: "gearshape.fill")
                    }
                }
            }
            .navigationTitle("Профиль")
            .alert("Сохранить профиль", isPresented: $showSaveSlotAlert) {
                TextField("Название профиля", text: $slotNameInput)
                Button("Отмена", role: .cancel) {}
                Button("Сохранить") {
                    if let payload = try? BackupService.exportBackupData(context: modelContext) {
                        let slot = SavedProfileSlot(
                            label: slotNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? profile.name : slotNameInput,
                            goalSummary: profile.primaryGoal.displayName,
                            updatedAt: Date(),
                            backupPayloadData: payload
                        )
                        prefs.savedProfileBackups.insert(slot, at: 0)
                        HapticManager.shared.success()
                        statusMessage = "Снимок профиля сохранён локально."
                    }
                }
            } message: {
                Text("Снимок сохранит ваши тренировки, рекорды, дневник питания и настройки для быстрого переключения.")
            }
        }
    }
}
