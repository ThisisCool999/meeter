import Foundation
import SwiftData

@MainActor
enum GroupReminderInbox {
    static func materialize(context: ModelContext) {
        let settings = (try? context.fetch(FetchDescriptor<AppSettings>()))?.first
        let blocked = Set((settings?.blockedEmails ?? []).map { $0.lowercased() })
        let groupReminders = (try? context.fetch(FetchDescriptor<GroupReminder>())) ?? []
        guard !groupReminders.isEmpty else { return }
        let existing = (try? context.fetch(FetchDescriptor<ReminderItem>())) ?? []
        let alreadyHave = Set(existing.map { $0.sourceGroupReminderUUID }.filter { !$0.isEmpty })
        let dismissed = Set(settings?.dismissedGroupReminderUUIDs ?? [])

        var changed = false
        for reminder in groupReminders {
            guard !reminder.uuid.isEmpty else { continue }
            if !reminder.createdByEmail.isEmpty, blocked.contains(reminder.createdByEmail.lowercased()) { continue }
            if alreadyHave.contains(reminder.uuid) { continue }
            if dismissed.contains(reminder.uuid) { continue }
            let item = ReminderItem(title: reminder.title, notes: reminder.notes, dueDate: reminder.dueDate)
            item.sourceGroupReminderUUID = reminder.uuid
            item.sourceGroupName = reminder.group?.name ?? ""
            context.insert(item)
            changed = true
        }
        if changed {
            try? context.save()
            Task { @MainActor in await NotificationScheduler.shared.refresh(context: context) }
        }
    }
}
