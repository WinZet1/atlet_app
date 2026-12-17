import SwiftData
import SwiftUI

struct ProfileHubView: View {
    @Query private var profiles: [UserProfile]
    @Query private var sessions: [WorkoutSessionRecord]
    @Query private var personalRecords: [PersonalRecordEntity]

    private var profile: UserProfile { profiles.first ?? UserProfile() }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(Color.atletAccent)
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
                        Label("Настройки, уведомления и резервная копия", systemImage: "gearshape.fill")
                    }
                }
            }
            .navigationTitle("Профиль")
        }
    }
}
