import Foundation
import UserNotifications

final class NotificationDelegateHelper: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()

    private let center = UNUserNotificationCenter.current()
    private let delegateHelper = NotificationDelegateHelper()

    private enum IdentifierPrefix {
        static let restTimer = "atlet.rest_timer"
        static let workout = "atlet.workout_reminder."
        static let meal = "atlet.meal_reminder."
        static let cycle = "atlet.cycle_reminder"
        static let deload = "atlet.deload_reminder"
        static let recovery = "atlet.recovery_reminder"
    }

    private init() {
        center.delegate = delegateHelper
    }

    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    func scheduleRestTimerNotification(after seconds: TimeInterval) {
        guard seconds > 1 else { return }
        center.removePendingNotificationRequests(withIdentifiers: [IdentifierPrefix.restTimer])

        let content = UNMutableNotificationContent()
        content.title = "Отдых завершён"
        content.body = "Пора приступать к следующему подходу."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: IdentifierPrefix.restTimer, content: content, trigger: trigger)
        center.add(request)
    }

    func cancelRestTimerNotification() {
        center.removePendingNotificationRequests(withIdentifiers: [IdentifierPrefix.restTimer])
    }

    func syncAllReminders(settings: UserSettingsRecord, profile: UserProfile?, activeProgram: WorkoutProgramRecord?) async {
        let granted = await requestAuthorizationIfNeeded()
        guard granted else { return }

        // Clear and re-register each category independently based on user preferences
        await clearRequests(withPrefix: IdentifierPrefix.workout)
        if settings.enableWorkoutReminders {
            let days = profile?.preferredDays ?? [.mon, .wed, .fri]
            for day in days {
                var components = DateComponents()
                components.weekday = day.calendarWeekday
                components.hour = settings.workoutReminderHour
                components.minute = settings.workoutReminderMinute

                let content = UNMutableNotificationContent()
                content.title = "День тренировки по плану"
                content.body = "Когда будете готовы, откройте «Атлет», чтобы начать занятие в удобном темпе."
                content.sound = .default

                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                let req = UNNotificationRequest(identifier: "\(IdentifierPrefix.workout)\(day.rawValue)", content: content, trigger: trigger)
                try? await center.add(req)
            }
        }

        await clearRequests(withPrefix: IdentifierPrefix.meal)
        if settings.enableMealReminders {
            let slots: [(String, Int, String)] = [
                ("breakfast", 9, "Время для сбалансированного завтрака"),
                ("lunch", 13, "Запланированный обед по рациону"),
                ("dinner", 19, "Ужин для восстановления после дня")
            ]
            for (key, hour, body) in slots {
                var comp = DateComponents()
                comp.hour = hour
                comp.minute = 0
                let content = UNMutableNotificationContent()
                content.title = "Напоминание о питании"
                content.body = body
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: comp, repeats: true)
                let req = UNNotificationRequest(identifier: "\(IdentifierPrefix.meal)\(key)", content: content, trigger: trigger)
                try? await center.add(req)
            }
        }

        center.removePendingNotificationRequests(withIdentifiers: [
            IdentifierPrefix.cycle,
            IdentifierPrefix.deload,
            IdentifierPrefix.recovery
        ])

        if settings.enableCycleNotifications, let program = activeProgram {
            var comp = DateComponents()
            comp.weekday = 2 // Monday morning weekly cycle digest
            comp.hour = 9
            comp.minute = 30
            let content = UNMutableNotificationContent()
            content.title = "Новая неделя тренировочного цикла"
            content.body = "Программа «\(program.name)» — неделя \(program.currentCycleWeek) из \(program.durationWeeks)."
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: comp, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: IdentifierPrefix.cycle, content: content, trigger: trigger))
        }

        if settings.enableDeloadNotifications, let program = activeProgram {
            let isMinor = profile?.isMinor ?? false
            let nextWeekPrescription = PeriodizationEngine.prescription(
                for: program.periodizationType,
                week: min(program.durationWeeks, program.currentCycleWeek + 1),
                totalWeeks: program.durationWeeks,
                isMinor: isMinor
            )
            if nextWeekPrescription.isDeloadWeek {
                var comp = DateComponents()
                comp.weekday = 1 // Sunday evening heads-up
                comp.hour = 19
                comp.minute = 0
                let content = UNMutableNotificationContent()
                content.title = "Впереди разгрузочная неделя"
                content.body = "Сниженный объём поможет восстановить связки и подготовиться к новому росту."
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: comp, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: IdentifierPrefix.deload, content: content, trigger: trigger))
            }
        }

        if settings.enableRecoveryReminders {
            var comp = DateComponents()
            comp.weekday = 7 // Saturday gentle recovery note
            comp.hour = 11
            comp.minute = 0
            let content = UNMutableNotificationContent()
            content.title = "Фокус на восстановление"
            content.body = "Достаточный сон, вода и спокойная прогулка ускоряют прогресс не хуже самой тренировки."
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: comp, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: IdentifierPrefix.recovery, content: content, trigger: trigger))
        }
    }

    private func clearRequests(withPrefix prefix: String) async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }
}
