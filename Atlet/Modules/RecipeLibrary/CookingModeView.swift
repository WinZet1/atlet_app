import SwiftUI
import UIKit

enum CookingTimerExtractor {
    static func extractSeconds(from stepText: String) -> Int? {
        let lower = stepText.lowercased()
        let pattern = #"(\d+)\s*(?:[–-]\s*(\d+)\s*)?(мин|минут\w*|сек\w*|ч|час\w*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(lower.startIndex..<lower.endIndex, in: lower)
        guard let match = regex.firstMatch(in: lower, range: range),
              match.numberOfRanges >= 4,
              let numRange = Range(match.range(at: 1), in: lower),
              let value = Int(lower[numRange]),
              let unitRange = Range(match.range(at: 3), in: lower) else {
            return nil
        }
        let unit = String(lower[unitRange])
        if unit.hasPrefix("ч") { return value * 3600 }
        if unit.hasPrefix("сек") { return max(10, value) }
        return value * 60
    }
}

struct CookingModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let recipe: RecipeRecord
    let servings: Double

    @State private var currentStepIndex = 0
    @State private var showIngredientsSheet = false
    @State private var remainingSeconds = 0
    @State private var timerTotalSeconds = 0
    @State private var isTimerRunning = false
    @State private var kitchenTimer: Timer?

    private var steps: [String] { recipe.steps }
    private var scaleFactor: Double { servings / Double(max(1, recipe.servings)) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                ProgressView(value: Double(currentStepIndex + 1) / Double(max(1, steps.count)))
                    .tint(Color.atletSuccess)
                    .padding(.horizontal, 16)

                HStack {
                    Text("Шаг \(currentStepIndex + 1) из \(max(1, steps.count))")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.atletAccent)
                    Spacer()
                    Button {
                        showIngredientsSheet = true
                    } label: {
                        Label("Ингредиенты", systemImage: "list.bullet")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.atletSecondarySurface)
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 16)

                Spacer()

                if steps.indices.contains(currentStepIndex) {
                    AtletCard(padding: 20) {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(steps[currentStepIndex])
                                .font(.title3.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)

                            if let suggestedSecs = CookingTimerExtractor.extractSeconds(from: steps[currentStepIndex]) {
                                Divider()
                                HStack {
                                    Label(
                                        isTimerRunning || remainingSeconds > 0
                                        ? "Таймер: \(formatTime(remainingSeconds))"
                                        : "Таймер шага: \(formatTime(suggestedSecs))",
                                        systemImage: "timer"
                                    )
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(isTimerRunning ? Color.atletAccent : Color.atletTextPrimary)

                                    Spacer()

                                    if isTimerRunning {
                                        Button("Пауза") {
                                            pauseTimer()
                                        }
                                        .buttonStyle(.bordered)
                                    } else {
                                        Button(remainingSeconds > 0 ? "Продолжить" : "Старт") {
                                            startTimer(seconds: remainingSeconds > 0 ? remainingSeconds : suggestedSecs)
                                        }
                                        .buttonStyle(.borderedProminent)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))
                }

                Spacer()

                HStack(spacing: 12) {
                    if currentStepIndex > 0 {
                        AtletSecondaryButton(title: "Назад", systemImage: "chevron.left") {
                            stopTimer()
                            withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
                                currentStepIndex -= 1
                            }
                        }
                    }

                    if currentStepIndex < steps.count - 1 {
                        AtletPrimaryButton(title: "Следующий шаг", systemImage: "chevron.right") {
                            stopTimer()
                            withAnimation(AtletAnimation.spring(reduceMotion: reduceMotion)) {
                                currentStepIndex += 1
                            }
                        }
                    } else {
                        AtletPrimaryButton(title: "Блюдо готово!", systemImage: "checkmark.seal.fill", tint: .atletSuccess) {
                            stopTimer()
                            AppPreferencesStore.shared.recordCookedRecipe(recipe.key)
                            HapticManager.shared.workoutCompleted()
                            dismiss()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .background(Color.atletBackground)
            .navigationTitle(recipe.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") {
                        stopTimer()
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showIngredientsSheet) {
                NavigationStack {
                    List(recipe.ingredients) { ing in
                        HStack {
                            Text(ing.foodName)
                            Spacer()
                            Text("\(Int((ing.grams * scaleFactor).rounded())) г")
                                .fontWeight(.semibold)
                                .monospacedDigit()
                        }
                    }
                    .navigationTitle("Ингредиенты (\(String(format: "%.1f", servings)) порц.)")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Готово") { showIngredientsSheet = false }
                        }
                    }
                }
            }
            .onAppear {
                UIApplication.shared.isIdleTimerDisabled = true
            }
            .onDisappear {
                UIApplication.shared.isIdleTimerDisabled = false
                stopTimer()
            }
        }
    }

    private func startTimer(seconds: Int) {
        if remainingSeconds <= 0 {
            remainingSeconds = seconds
            timerTotalSeconds = seconds
        }
        isTimerRunning = true
        kitchenTimer?.invalidate()
        kitchenTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in
                if remainingSeconds > 1 {
                    remainingSeconds -= 1
                } else {
                    remainingSeconds = 0
                    isTimerRunning = false
                    kitchenTimer?.invalidate()
                    kitchenTimer = nil
                    HapticManager.shared.restTimerFinished()
                }
            }
        }
        HapticManager.shared.selection()
    }

    private func pauseTimer() {
        isTimerRunning = false
        kitchenTimer?.invalidate()
        kitchenTimer = nil
        HapticManager.shared.selection()
    }

    private func stopTimer() {
        isTimerRunning = false
        remainingSeconds = 0
        kitchenTimer?.invalidate()
        kitchenTimer = nil
    }

    private func formatTime(_ secs: Int) -> String {
        let m = secs / 60
        let s = secs % 60
        return String(format: "%d:%02d", m, s)
    }
}
