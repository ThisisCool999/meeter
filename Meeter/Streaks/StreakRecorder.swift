import Foundation
import SwiftData

@MainActor
enum StreakRecorder {
    static func recordToday(context: ModelContext, calendar: Calendar = .current) {
        let record = todayRecord(context: context, calendar: calendar)
        guard !record.markedDayOff else { return }

        let today = calendar.startOfDay(for: .now)
        let reminders = (try? context.fetch(FetchDescriptor<ReminderItem>())) ?? []
        let dueToday = reminders.filter { reminder in
            guard let due = reminder.dueDate else { return false }
            return calendar.isDate(due, inSameDayAs: today)
        }
        let done = dueToday.filter { $0.isDone }.count
        record.tasksDue = dueToday.count
        record.tasksCompleted = done

        let settings = (try? context.fetch(FetchDescriptor<AppSettings>()))?.first
        switch settings?.streakGoal ?? .finishDue {
        case .showUp, .custom:
            record.didShowUp = true
        case .finishDue:
            record.didShowUp = dueToday.isEmpty || done == dueToday.count
        }
    }

    static func setDayOff(_ on: Bool, context: ModelContext, calendar: Calendar = .current) {
        let record = todayRecord(context: context, calendar: calendar)
        record.markedDayOff = on
        if !on { recordToday(context: context, calendar: calendar) }
    }

    private static func todayRecord(context: ModelContext, calendar: Calendar) -> DayRecord {
        let today = calendar.startOfDay(for: .now)
        let records = (try? context.fetch(FetchDescriptor<DayRecord>())) ?? []
        if let existing = records.first(where: { calendar.isDate($0.date, inSameDayAs: today) }) {
            return existing
        }
        let created = DayRecord(date: today)
        context.insert(created)
        return created
    }
}
