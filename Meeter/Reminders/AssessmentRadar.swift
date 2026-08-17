import Foundation

enum AssessmentRadar {
    static func occurrences(events: [EventItem], reminders: [ReminderItem], calendar: Calendar = .current) -> [AssessmentOccurrence] {
        var result: [AssessmentOccurrence] = []
        var seen = Set<String>()
        func add(_ date: Date, _ title: String) {
            let day = calendar.startOfDay(for: date).timeIntervalSinceReferenceDate
            let key = "\(day)|\(title.lowercased().trimmingCharacters(in: .whitespaces))"
            guard seen.insert(key).inserted else { return }
            result.append(AssessmentOccurrence(date: date, title: title))
        }
        for event in events where event.isAssessment {
            add(event.date, event.title)
        }
        for reminder in reminders where reminder.gradeCategory != nil && !reminder.isDone {
            if let due = reminder.dueDate {
                add(due, reminder.title)
            }
        }
        return result
    }

    static func conflicts(events: [EventItem], reminders: [ReminderItem], calendar: Calendar = .current) -> [DayConflict] {
        ConflictDetector.conflicts(occurrences(events: events, reminders: reminders, calendar: calendar), calendar: calendar)
    }
}
