import Foundation

struct ScheduleSpec {
    var system: ScheduleSystem
    var cycleLength: Int
    var anchorDate: Date
    var dayTypeNames: [String]
    var weekendsOff: Bool
}

struct DayExceptionSpec {
    var date: Date
    var isSchoolDay: Bool
    var forcedDayTypeIndex: Int?
}

struct MeetingDef {
    var id: String
    var weekday: Int?
    var dayTypeIndex: Int?
    var startMinutes: Int
    var endMinutes: Int
}

struct DayTypeResolution: Equatable {
    var isSchoolDay: Bool
    var dayTypeIndex: Int?
    var dayTypeName: String?
}

enum ScheduleEngine {
    static func resolve(date: Date,
                        spec: ScheduleSpec,
                        exceptions: [DayExceptionSpec],
                        calendar: Calendar = .current) -> DayTypeResolution {
        let day = calendar.startOfDay(for: date)

        if let exception = exceptions.first(where: { calendar.isDate($0.date, inSameDayAs: day) }) {
            if !exception.isSchoolDay {
                return DayTypeResolution(isSchoolDay: false, dayTypeIndex: nil, dayTypeName: nil)
            }
            if let forced = exception.forcedDayTypeIndex {
                return DayTypeResolution(isSchoolDay: true, dayTypeIndex: forced, dayTypeName: name(spec, forced))
            }
        }

        if spec.weekendsOff && isWeekend(day, calendar: calendar) {
            return DayTypeResolution(isSchoolDay: false, dayTypeIndex: nil, dayTypeName: nil)
        }

        switch spec.system {
        case .weekly:
            let weekday = calendar.component(.weekday, from: day)
            return DayTypeResolution(isSchoolDay: true, dayTypeIndex: weekday, dayTypeName: weekdayName(weekday, calendar: calendar))
        case .abRotation, .cycle:
            let length = max(1, spec.system == .abRotation ? 2 : spec.cycleLength)
            let anchor = calendar.startOfDay(for: spec.anchorDate)
            guard day >= anchor else {
                return DayTypeResolution(isSchoolDay: false, dayTypeIndex: nil, dayTypeName: nil)
            }
            let count = schoolDayCount(from: anchor, to: day, spec: spec, exceptions: exceptions, calendar: calendar)
            guard count > 0 else {
                return DayTypeResolution(isSchoolDay: false, dayTypeIndex: nil, dayTypeName: nil)
            }
            let index = (count - 1) % length
            return DayTypeResolution(isSchoolDay: true, dayTypeIndex: index, dayTypeName: name(spec, index))
        }
    }

    static func isSchoolDay(_ date: Date,
                            spec: ScheduleSpec,
                            exceptions: [DayExceptionSpec],
                            calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        if let exception = exceptions.first(where: { calendar.isDate($0.date, inSameDayAs: day) }) {
            return exception.isSchoolDay
        }
        if spec.weekendsOff && isWeekend(day, calendar: calendar) {
            return false
        }
        return true
    }

    private static func isWeekend(_ date: Date, calendar: Calendar) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        return weekday == 1 || weekday == 7
    }

    private static func schoolDayCount(from anchor: Date,
                                       to day: Date,
                                       spec: ScheduleSpec,
                                       exceptions: [DayExceptionSpec],
                                       calendar: Calendar) -> Int {
        var count = 0
        var cursor = anchor
        while cursor <= day {
            if isSchoolDay(cursor, spec: spec, exceptions: exceptions, calendar: calendar) {
                count += 1
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return count
    }

    private static func name(_ spec: ScheduleSpec, _ index: Int) -> String? {
        guard index >= 0, index < spec.dayTypeNames.count else { return nil }
        return spec.dayTypeNames[index]
    }

    private static func weekdayName(_ weekday: Int, calendar: Calendar) -> String {
        let symbols = calendar.weekdaySymbols
        let idx = weekday - 1
        guard idx >= 0, idx < symbols.count else { return "" }
        return symbols[idx]
    }
}
