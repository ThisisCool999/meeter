import Foundation

struct AssessmentOccurrence {
    var date: Date
    var title: String
}

struct DayConflict: Identifiable {
    var day: Date
    var titles: [String]
    var id: Date { day }
}

enum ConflictDetector {
    static func conflicts(_ occurrences: [AssessmentOccurrence],
                          calendar: Calendar = .current,
                          threshold: Int = 2) -> [DayConflict] {
        var byDay: [Date: [String]] = [:]
        for occurrence in occurrences {
            let day = calendar.startOfDay(for: occurrence.date)
            byDay[day, default: []].append(occurrence.title)
        }
        return byDay
            .filter { $0.value.count >= threshold }
            .map { DayConflict(day: $0.key, titles: $0.value.sorted()) }
            .sorted { $0.day < $1.day }
    }

    static func conflictDays(_ occurrences: [AssessmentOccurrence],
                             calendar: Calendar = .current,
                             threshold: Int = 2) -> Set<Date> {
        Set(conflicts(occurrences, calendar: calendar, threshold: threshold).map { $0.day })
    }
}
