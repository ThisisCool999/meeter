import Foundation

enum RecurrenceEngine {
    static func occurrences(kind: RecurrenceKind,
                            weekday: Int?,
                            dayTypeIndex: Int?,
                            hour: Int,
                            minute: Int,
                            from start: Date,
                            days: Int,
                            spec: ScheduleSpec,
                            exceptions: [DayExceptionSpec],
                            calendar: Calendar = .current) -> [Date] {
        guard kind != .none, days > 0 else { return [] }
        var result: [Date] = []
        let startDay = calendar.startOfDay(for: start)
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: startDay) else { continue }
            if matches(kind: kind, weekday: weekday, dayTypeIndex: dayTypeIndex,
                       day: day, spec: spec, exceptions: exceptions, calendar: calendar),
               let due = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) {
                result.append(due)
            }
        }
        return result
    }

    private static func matches(kind: RecurrenceKind,
                                weekday: Int?,
                                dayTypeIndex: Int?,
                                day: Date,
                                spec: ScheduleSpec,
                                exceptions: [DayExceptionSpec],
                                calendar: Calendar) -> Bool {
        switch kind {
        case .none:
            return false
        case .daily:
            return true
        case .weekly:
            return calendar.component(.weekday, from: day) == weekday
        case .schoolDays:
            return ScheduleEngine.resolve(date: day, spec: spec, exceptions: exceptions, calendar: calendar).isSchoolDay
        case .dayType:
            let resolution = ScheduleEngine.resolve(date: day, spec: spec, exceptions: exceptions, calendar: calendar)
            return resolution.isSchoolDay && resolution.dayTypeIndex == dayTypeIndex
        }
    }
}
