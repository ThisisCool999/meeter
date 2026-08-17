import Foundation
import SwiftData

@MainActor
enum RecurringReminderPlanner {
    static let windowDays = 7

    static func materialize(context: ModelContext, calendar: Calendar = .current) {
        let templates = (try? context.fetch(FetchDescriptor<RecurringReminder>())) ?? []
        guard !templates.isEmpty else { return }
        guard let config = (try? context.fetch(FetchDescriptor<ScheduleConfig>()))?.first else { return }
        let exceptions = (try? context.fetch(FetchDescriptor<SchoolDayException>())) ?? []
        let spec = ScheduleAdapter.spec(from: config)
        let specExceptions = ScheduleAdapter.exceptions(from: exceptions)
        let todayKey = dayKey(calendar.startOfDay(for: .now), calendar: calendar)

        var changed = false
        for template in templates where template.isActive && !template.uuid.isEmpty {
            let dates = RecurrenceEngine.occurrences(kind: template.kind,
                                                     weekday: template.weekday,
                                                     dayTypeIndex: template.dayTypeIndex,
                                                     hour: template.hour,
                                                     minute: template.minute,
                                                     from: .now,
                                                     days: windowDays,
                                                     spec: spec,
                                                     exceptions: specExceptions,
                                                     calendar: calendar)
            var keys = Set(template.generatedKeys)
            for due in dates {
                let key = dayKey(due, calendar: calendar)
                guard !keys.contains(key) else { continue }
                let item = ReminderItem(title: template.title,
                                        notes: template.notes,
                                        dueDate: due,
                                        leadOffsetsMinutes: template.leadOffsetsMinutes,
                                        commitment: template.commitment)
                item.sourceRecurringUUID = template.uuid
                context.insert(item)
                keys.insert(key)
                changed = true
            }
            let pruned = keys.filter { $0 >= todayKey }
            if pruned.count != template.generatedKeys.count || changed {
                template.generatedKeys = Array(pruned).sorted()
            }
        }
        if changed {
            try? context.save()
            Task { @MainActor in await NotificationScheduler.shared.refresh(context: context) }
        }
    }

    static func stop(_ template: RecurringReminder, context: ModelContext, calendar: Calendar = .current) {
        let uuid = template.uuid
        let now = Date.now
        let descriptor = FetchDescriptor<ReminderItem>(predicate: #Predicate { $0.sourceRecurringUUID == uuid })
        if let upcoming = try? context.fetch(descriptor) {
            for item in upcoming where !item.isDone && (item.dueDate ?? .distantPast) >= now {
                context.delete(item)
            }
        }
        context.delete(template)
        try? context.save()
        Task { @MainActor in await NotificationScheduler.shared.refresh(context: context) }
    }

    private static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
