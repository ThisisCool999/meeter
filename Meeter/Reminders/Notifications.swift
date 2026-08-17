import Foundation
import SwiftData
import UserNotifications

struct PlannedNotification: Identifiable {
    let id: String
    let title: String
    let body: String
    let fireDate: Date
    var categoryIdentifier: String? = nil
    var userInfo: [String: String] = [:]
}

enum ReminderWindowBuilder {
    static func build(reminders: [ReminderItem], calendar: Calendar = .current) -> [PlannedNotification] {
        var planned: [PlannedNotification] = []
        for reminder in reminders where !reminder.isDone {
            let encoded = encodeID(reminder)
            let title = reminder.commitment?.name ?? "Reminder"
            let base = encoded ?? String(reminder.persistentModelID.hashValue)
            var userInfo: [String: String] = [:]
            if let encoded { userInfo["reminderID"] = encoded }
            if let due = reminder.dueDate {
                let offsets = Set(reminder.leadOffsetsMinutes + [0])
                for offset in offsets {
                    guard let fire = calendar.date(byAdding: .minute, value: -offset, to: due) else { continue }
                    planned.append(PlannedNotification(id: "\(base)-\(offset)", title: title, body: reminder.title, fireDate: fire,
                                                       categoryIdentifier: NotificationScheduler.reminderCategory,
                                                       userInfo: userInfo))
                }
            }
            if let snooze = reminder.snoozeUntil, snooze > .now {
                planned.append(PlannedNotification(id: "\(base)-snooze", title: title, body: reminder.title, fireDate: snooze,
                                                   categoryIdentifier: NotificationScheduler.reminderCategory,
                                                   userInfo: userInfo))
            }
        }
        return planned
    }

    static func encodeID(_ reminder: ReminderItem) -> String? {
        guard let data = try? JSONEncoder().encode(reminder.persistentModelID) else { return nil }
        return data.base64EncodedString()
    }
}

enum EventWindowBuilder {
    static func build(events: [EventItem], calendar: Calendar = .current) -> [PlannedNotification] {
        var planned: [PlannedNotification] = []
        for event in events where event.remindMe {
            let fire = calendar.date(byAdding: .minute, value: -max(0, event.leadMinutes), to: event.date) ?? event.date
            let encoded = (try? JSONEncoder().encode(event.persistentModelID))?.base64EncodedString()
            let id = "event-\(encoded ?? String(event.persistentModelID.hashValue))"
            planned.append(PlannedNotification(id: id, title: event.title, body: body(for: event, calendar: calendar), fireDate: fire))
        }
        return planned
    }

    private static func body(for event: EventItem, calendar: Calendar) -> String {
        var parts: [String] = []
        if event.isAllDay {
            parts.append("All day")
        } else {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            parts.append("Starts \(formatter.string(from: event.date))")
        }
        if !event.location.isEmpty { parts.append(event.location) }
        return parts.joined(separator: " · ")
    }
}

@MainActor
final class NotificationScheduler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationScheduler()

    static let reminderCategory = "MEETER_REMINDER"
    static let completeAction = "MEETER_COMPLETE"
    static let snoozeAction = "MEETER_SNOOZE"

    private let center = UNUserNotificationCenter.current()
    private let maxPending = 60
    private var container: ModelContainer?

    private override init() { super.init() }

    func configure(container: ModelContainer) {
        self.container = container
        center.delegate = self
        let complete = UNNotificationAction(identifier: Self.completeAction, title: "Mark done", options: [])
        let snooze = UNNotificationAction(identifier: Self.snoozeAction, title: "Snooze 1 hour", options: [])
        let category = UNNotificationCategory(identifier: Self.reminderCategory,
                                              actions: [complete, snooze],
                                              intentIdentifiers: [],
                                              options: [])
        center.setNotificationCategories([category])
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    private(set) var lastAuthError = ""

    @discardableResult
    func requestAuthorization() async -> Bool {
        do {
            lastAuthError = ""
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            lastAuthError = error.localizedDescription
            return false
        }
    }

    func authorizationStatusText() async -> String {
        let status: String
        switch await authorizationStatus() {
        case .notDetermined: status = "not yet asked"
        case .denied: status = "denied — enable in System Settings ▸ Notifications ▸ Meeter"
        case .authorized: status = "allowed"
        case .provisional: status = "provisional"
        case .ephemeral: status = "ephemeral"
        @unknown default: status = "unknown"
        }
        return lastAuthError.isEmpty ? status : "\(status) (\(lastAuthError))"
    }

    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        switch await authorizationStatus() {
        case .notDetermined: return await requestAuthorization()
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    func refresh(context: ModelContext) async {
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return }
        let reminders = (try? context.fetch(FetchDescriptor<ReminderItem>())) ?? []
        let events = (try? context.fetch(FetchDescriptor<EventItem>())) ?? []
        var planned = ReminderWindowBuilder.build(reminders: reminders)
        planned += EventWindowBuilder.build(events: events)
        await reschedule(planned)
    }

    func reschedule(_ planned: [PlannedNotification], calendar: Calendar = .current) async {
        center.removeAllPendingNotificationRequests()
        let upcoming = planned
            .filter { $0.fireDate > .now }
            .sorted { $0.fireDate < $1.fireDate }
            .prefix(maxPending)
        for item in upcoming {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            if let category = item.categoryIdentifier { content.categoryIdentifier = category }
            for (key, value) in item.userInfo { content.userInfo[key] = value }
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    func sendTest() async {
        guard await requestAuthorizationIfNeeded() else { return }
        let content = UNMutableNotificationContent()
        content.title = "Meeter"
        content.body = "Test notification — reminders are working! 🎉"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(identifier: "meeter-test", content: content, trigger: trigger)
        try? await center.add(request)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let actionID = response.actionIdentifier
        let reminderID = response.notification.request.content.userInfo["reminderID"] as? String
        Task { @MainActor in
            self.handle(actionID: actionID, reminderID: reminderID)
            completionHandler()
        }
    }

    private func handle(actionID: String, reminderID: String?) {
        guard let container, let reminderID,
              let reminder = Self.reminder(for: reminderID, context: container.mainContext) else { return }
        switch actionID {
        case Self.completeAction:
            reminder.isDone = true
            reminder.completedAt = .now
            reminder.snoozeUntil = nil
            try? container.mainContext.save()
            Task { @MainActor in await self.refresh(context: container.mainContext) }
        case Self.snoozeAction:
            reminder.snoozeUntil = Calendar.current.date(byAdding: .hour, value: 1, to: .now)
            try? container.mainContext.save()
            Task { @MainActor in await self.refresh(context: container.mainContext) }
        default:
            break
        }
    }

    private static func reminder(for encoded: String, context: ModelContext) -> ReminderItem? {
        guard let data = Data(base64Encoded: encoded),
              let pid = try? JSONDecoder().decode(PersistentIdentifier.self, from: data) else { return nil }
        let all = (try? context.fetch(FetchDescriptor<ReminderItem>())) ?? []
        return all.first { $0.persistentModelID == pid }
    }
}
