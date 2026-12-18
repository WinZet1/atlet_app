import AudioToolbox
import Foundation
import Observation

@MainActor
@Observable
final class RestTimerManager {
    var isRunning: Bool = false
    var totalSeconds: Int = 90
    var remainingSeconds: Int = 0
    var endDate: Date?

    private var timer: Timer?
    var notificationsEnabled: Bool = true

    func start(seconds: Int) {
        let clamped = max(5, seconds)
        totalSeconds = clamped
        remainingSeconds = clamped
        let targetDate = Date().addingTimeInterval(TimeInterval(clamped))
        endDate = targetDate
        isRunning = true

        if notificationsEnabled {
            NotificationManager.shared.scheduleRestTimerNotification(after: TimeInterval(clamped))
        }

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    func adjust(by deltaSeconds: Int) {
        guard isRunning, let currentEnd = endDate else { return }
        let newEnd = currentEnd.addingTimeInterval(TimeInterval(deltaSeconds))
        let newRemaining = Int(ceil(newEnd.timeIntervalSinceNow))
        if newRemaining <= 0 {
            completeTimer()
        } else {
            endDate = newEnd
            remainingSeconds = newRemaining
            totalSeconds = max(totalSeconds, newRemaining)
            if notificationsEnabled {
                NotificationManager.shared.scheduleRestTimerNotification(after: TimeInterval(newRemaining))
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        remainingSeconds = 0
        endDate = nil
        NotificationManager.shared.cancelRestTimerNotification()
    }

    func tick() {
        guard isRunning, let endDate else { return }
        let diff = Int(ceil(endDate.timeIntervalSinceNow))
        if diff <= 0 {
            completeTimer()
        } else {
            remainingSeconds = diff
        }
    }

    var progressFraction: Double {
        guard isRunning, totalSeconds > 0 else { return 0 }
        return min(1.0, max(0.0, Double(remainingSeconds) / Double(totalSeconds)))
    }

    private func completeTimer() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        remainingSeconds = 0
        endDate = nil
        NotificationManager.shared.cancelRestTimerNotification()
        HapticManager.shared.restTimerFinished()
        AudioServicesPlaySystemSound(1005)
    }

    var formattedRemaining: String {
        let mins = remainingSeconds / 60
        let secs = remainingSeconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
