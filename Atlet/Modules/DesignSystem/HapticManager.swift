import CoreHaptics
import UIKit

@MainActor
final class HapticManager {
    static let shared = HapticManager()

    var isEnabled: Bool = true

    private let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private let heavyGenerator = UIImpactFeedbackGenerator(style: .heavy)
    private let softGenerator = UIImpactFeedbackGenerator(style: .soft)
    private let notificationGenerator = UINotificationFeedbackGenerator()
    private let selectionGenerator = UISelectionFeedbackGenerator()
    private var engine: CHHapticEngine?

    private init() {
        prepareEngineIfSupported()
    }

    private func prepareEngineIfSupported() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let newEngine = try CHHapticEngine()
            newEngine.resetHandler = { [weak self] in
                Task { @MainActor in
                    try? self?.engine?.start()
                }
            }
            newEngine.stoppedHandler = { _ in }
            try newEngine.start()
            engine = newEngine
        } catch {
            engine = nil
        }
    }

    // MARK: - Section 7 Differentiated Haptic Events

    /// Переключение вкладки — лёгкая
    func tabSwitch() {
        guard isEnabled else { return }
        softGenerator.prepare()
        softGenerator.impactOccurred(intensity: 0.55)
    }

    /// Нажатие основной кнопки — лёгкая
    func primaryButton() {
        guard isEnabled else { return }
        lightGenerator.prepare()
        lightGenerator.impactOccurred(intensity: 0.72)
    }

    /// Завершение подхода — средняя
    func setCompleted() {
        guard isEnabled else { return }
        mediumGenerator.prepare()
        mediumGenerator.impactOccurred(intensity: 0.88)
    }

    /// Изменение рабочего веса — лёгкая
    func weightAdjusted() {
        guard isEnabled else { return }
        lightGenerator.prepare()
        lightGenerator.impactOccurred(intensity: 0.48)
    }

    /// Завершение упражнения — подтверждающая
    func exerciseCompleted() {
        guard isEnabled else { return }
        if !playCoreHapticPattern([
            (time: 0.0, intensity: 0.55, sharpness: 0.6),
            (time: 0.09, intensity: 0.9, sharpness: 0.85)
        ]) {
            notificationGenerator.prepare()
            notificationGenerator.notificationOccurred(.success)
        }
    }

    /// Окончание таймера отдыха — уведомляющая
    func restTimerFinished() {
        guard isEnabled else { return }
        if !playCoreHapticPattern([
            (time: 0.0, intensity: 0.75, sharpness: 0.75),
            (time: 0.14, intensity: 0.95, sharpness: 0.9)
        ]) {
            notificationGenerator.prepare()
            notificationGenerator.notificationOccurred(.warning)
        }
    }

    /// Установление личного рекорда — выразительная
    func personalRecord() {
        guard isEnabled else { return }
        if !playCoreHapticPattern([
            (time: 0.0, intensity: 0.55, sharpness: 0.5),
            (time: 0.08, intensity: 0.8, sharpness: 0.75),
            (time: 0.18, intensity: 1.0, sharpness: 0.95)
        ]) {
            heavyGenerator.prepare()
            heavyGenerator.impactOccurred(intensity: 1.0)
            notificationGenerator.prepare()
            notificationGenerator.notificationOccurred(.success)
        }
    }

    /// Завершение тренировки — подтверждающая
    func workoutCompleted() {
        guard isEnabled else { return }
        if !playCoreHapticPattern([
            (time: 0.0, intensity: 0.65, sharpness: 0.55),
            (time: 0.11, intensity: 0.95, sharpness: 0.85)
        ]) {
            notificationGenerator.prepare()
            notificationGenerator.notificationOccurred(.success)
        }
    }

    /// Успешное распознавание блюда — подтверждающая
    func foodRecognized() {
        guard isEnabled else { return }
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.success)
    }

    /// Ошибка выполнения действия — предупреждающая
    func actionError() {
        guard isEnabled else { return }
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.error)
    }

    // MARK: - Legacy API Compatibility

    func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard isEnabled else { return }
        switch style {
        case .medium:
            mediumGenerator.prepare()
            mediumGenerator.impactOccurred()
        case .heavy, .rigid:
            heavyGenerator.prepare()
            heavyGenerator.impactOccurred()
        case .soft:
            softGenerator.prepare()
            softGenerator.impactOccurred()
        default:
            lightGenerator.prepare()
            lightGenerator.impactOccurred()
        }
    }

    func selection() {
        guard isEnabled else { return }
        selectionGenerator.prepare()
        selectionGenerator.selectionChanged()
    }

    func success() {
        guard isEnabled else { return }
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.success)
    }

    func warning() {
        guard isEnabled else { return }
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.warning)
    }

    func error() {
        guard isEnabled else { return }
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.error)
    }

    private func playCoreHapticPattern(_ steps: [(time: TimeInterval, intensity: Float, sharpness: Float)]) -> Bool {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }
        if engine == nil {
            prepareEngineIfSupported()
        }
        guard let engine else { return false }
        do {
            try engine.start()
            let events = steps.map { step in
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: step.intensity),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: step.sharpness)
                    ],
                    relativeTime: step.time
                )
            }
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            return false
        }
    }
}
