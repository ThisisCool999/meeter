import Foundation

struct DayOutcome {
    var date: Date
    var didShowUp: Bool
    var markedDayOff: Bool
}

struct StreakResult: Equatable {
    var current: Int
    var longest: Int
    var lifetimeDaysShownUp: Int
}

enum StreakEngine {
    static func compute(outcomes: [DayOutcome],
                        spec: ScheduleSpec,
                        exceptions: [DayExceptionSpec],
                        asOf today: Date,
                        freezesAvailable: Int,
                        calendar: Calendar = .current) -> StreakResult {
        let lookup = Dictionary(outcomes.map { (calendar.startOfDay(for: $0.date), $0) },
                                uniquingKeysWith: { first, _ in first })
        let lifetime = outcomes.filter { $0.didShowUp && !$0.markedDayOff }.count
        let earliest = outcomes.map { calendar.startOfDay(for: $0.date) }.min()

        var current = 0
        var freezes = freezesAvailable
        var cursor = calendar.startOfDay(for: today)
        let todayStart = cursor
        var freezeMonth = monthKey(for: cursor, calendar: calendar)

        while true {
            let month = monthKey(for: cursor, calendar: calendar)
            if month != freezeMonth {
                freezes = freezesAvailable
                freezeMonth = month
            }
            if ScheduleEngine.isSchoolDay(cursor, spec: spec, exceptions: exceptions, calendar: calendar) {
                let outcome = lookup[cursor]
                let dayOff = outcome?.markedDayOff == true
                let shown = outcome?.didShowUp == true
                if !dayOff {
                    if shown {
                        current += 1
                    } else if cursor == todayStart {
                    } else if freezes > 0 {
                        freezes -= 1
                    } else {
                        break
                    }
                }
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
            if let earliest, cursor < earliest { break }
        }

        let longest = longestRun(lookup: lookup, spec: spec, exceptions: exceptions, calendar: calendar)
        return StreakResult(current: current, longest: max(longest, current), lifetimeDaysShownUp: lifetime)
    }

    private static func monthKey(for date: Date, calendar: Calendar) -> Int {
        let comps = calendar.dateComponents([.year, .month], from: date)
        return (comps.year ?? 0) * 12 + (comps.month ?? 0)
    }

    private static func longestRun(lookup: [Date: DayOutcome],
                                   spec: ScheduleSpec,
                                   exceptions: [DayExceptionSpec],
                                   calendar: Calendar) -> Int {
        guard let earliest = lookup.keys.min(), let latest = lookup.keys.max() else { return 0 }
        var best = 0
        var run = 0
        var cursor = earliest
        while cursor <= latest {
            if ScheduleEngine.isSchoolDay(cursor, spec: spec, exceptions: exceptions, calendar: calendar) {
                let outcome = lookup[cursor]
                let dayOff = outcome?.markedDayOff == true
                let shown = outcome?.didShowUp == true
                if !dayOff {
                    if shown {
                        run += 1
                        best = max(best, run)
                    } else {
                        run = 0
                    }
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return best
    }
}

enum StreakPlanner {
    static func result(records: [DayRecord],
                       config: ScheduleConfig,
                       exceptions: [SchoolDayException],
                       freezesAvailable: Int,
                       asOf: Date = .now,
                       calendar: Calendar = .current) -> StreakResult {
        let outcomes = records.map { DayOutcome(date: $0.date, didShowUp: $0.didShowUp, markedDayOff: $0.markedDayOff) }
        return StreakEngine.compute(outcomes: outcomes,
                                    spec: ScheduleAdapter.spec(from: config),
                                    exceptions: ScheduleAdapter.exceptions(from: exceptions),
                                    asOf: asOf,
                                    freezesAvailable: freezesAvailable,
                                    calendar: calendar)
    }
}
