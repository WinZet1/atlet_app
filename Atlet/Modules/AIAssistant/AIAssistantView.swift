import SwiftData
import SwiftUI

struct AIChatMessage: Identifiable, Equatable {
    let id = UUID()
    let isUser: Bool
    let text: String
    let timestamp = Date()
}

struct AIAssistantView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @Query private var programs: [WorkoutProgramRecord]
    @Query(sort: \WorkoutSessionRecord.finishedAt, order: .reverse) private var sessions: [WorkoutSessionRecord]
    @Query private var exercises: [ExerciseRecord]
    @Query private var recipes: [RecipeRecord]
    @Query private var settingsList: [UserSettingsRecord]

    @State private var messages: [AIChatMessage] = [
        AIChatMessage(
            isUser: false,
            text: "Здравствуйте! Я спортивный консультант «Атлет». Задайте вопрос о технике, прогрессии весов, замене упражнений, объёме программы или питании."
        )
    ]
    @State private var inputText = ""
    @State private var isThinking = false

    private let quickPrompts = [
        "Почему у меня перестал расти жим лёжа?",
        "Чем заменить жим гантелей?",
        "Достаточно ли упражнений на спину в моей программе?",
        "Как распределить тренировки на три дня в неделю?",
        "Проанализируй мои результаты за последний месяц",
        "Предложи сбалансированный обед после тренировки"
    ]

    private var settings: UserSettingsRecord? { settingsList.first }
    private var shareConsent: Bool { settings?.shareTrainingDataWithAI ?? false }

    var body: some View {
        VStack(spacing: 0) {
            // Privacy & mode bar
            VStack(spacing: 6) {
                if let settings {
                    Toggle("Разрешить анализ моих тренировок", isOn: Binding(
                        get: { settings.shareTrainingDataWithAI },
                        set: { newVal in
                            settings.shareTrainingDataWithAI = newVal
                            try? modelContext.save()
                        }
                    ))
                    .font(.caption.weight(.medium))
                }
                Text(hasRemoteBackend
                     ? "Режим: внешний backend + локальный резерв"
                     : "Режим: локальный спортивный консультант (офлайн, данные не покидают устройство)")
                    .font(.caption2)
                    .foregroundStyle(Color.atletTextSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.atletSurface)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        // Quick prompts
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickPrompts, id: \.self) { prompt in
                                    Button(prompt) {
                                        send(prompt)
                                    }
                                    .font(.caption)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.atletSurface)
                                    .foregroundStyle(Color.atletAccent)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().strokeBorder(Color.atletBorder, lineWidth: 0.7))
                                }
                            }
                        }

                        ForEach(messages) { msg in
                            HStack {
                                if msg.isUser { Spacer(minLength: 40) }
                                Text(msg.text)
                                    .font(.subheadline)
                                    .padding(12)
                                    .background(msg.isUser ? Color.atletAccent : Color.atletSurface)
                                    .foregroundStyle(msg.isUser ? .white : Color.atletTextPrimary)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(msg.isUser ? Color.clear : Color.atletBorder, lineWidth: 0.6)
                                    )
                                if !msg.isUser { Spacer(minLength: 40) }
                            }
                            .id(msg.id)
                        }

                        if isThinking {
                            HStack {
                                ProgressView()
                                    .padding(12)
                                    .background(Color.atletSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                Spacer()
                            }
                        }
                    }
                    .padding(16)
                }
                .background(Color.atletBackground)
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Задайте вопрос...", text: $inputText, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(10)
                    .background(Color.atletSecondarySurface)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                Button {
                    let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }
                    inputText = ""
                    send(text)
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.atletAccent)
                }
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isThinking)
            }
            .padding(12)
            .background(Color.atletSurface)
        }
        .navigationTitle("ИИ-помощник")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hasRemoteBackend: Bool {
        let url = settings?.aiBackendURL.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return url.lowercased().hasPrefix("https://")
    }

    private func send(_ text: String) {
        messages.append(AIChatMessage(isUser: true, text: text))
        isThinking = true

        let ctx = AIAdvisorContext(
            profile: profiles.first,
            activeProgram: programs.first(where: \.isActive),
            recentSessions: sessions,
            exerciseCatalog: exercises,
            recipes: recipes,
            allowPersonalDataAnalysis: shareConsent
        )

        Task {
            var replyText: String?
            if hasRemoteBackend, let endpoint = settings?.aiBackendURL {
                let summary: String? = shareConsent
                    ? "Тренировок всего: \(sessions.count), активная программа: \(ctx.activeProgram?.name ?? "нет")"
                    : nil
                replyText = try? await RemoteLLMClient.shared.sendPrompt(
                    query: text,
                    endpointURLString: endpoint,
                    contextSummary: summary
                )
            }

            let finalReply = replyText ?? LocalFitnessAdvisor.respond(to: text, context: ctx)
            await MainActor.run {
                messages.append(AIChatMessage(isUser: false, text: finalReply))
                isThinking = false
            }
        }
    }
}
