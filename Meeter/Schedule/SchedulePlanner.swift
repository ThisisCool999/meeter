import Foundation

enum ScheduleAdapter {
    static func spec(from config: ScheduleConfig) -> ScheduleSpec {
        ScheduleSpec(system: config.system,
                     cycleLength: config.cycleLength,
                     anchorDate: config.anchorDate,
                     dayTypeNames: config.dayTypeNames,
                     weekendsOff: config.weekendsOff)
    }

    static func exceptions(from list: [SchoolDayException]) -> [DayExceptionSpec] {
        list.map { DayExceptionSpec(date: $0.date, isSchoolDay: $0.isSchoolDay, forcedDayTypeIndex: $0.forcedDayTypeIndex) }
    }
}

struct ScheduleRow: Identifiable {
    let id: String
    let commitment: Commitment
    let slot: MeetingSlot
    var startMinutes: Int { slot.startMinutes }
    var endMinutes: Int { slot.endMinutes }
}

enum SchedulePlanner {
    static func resolution(for date: Date,
                           config: ScheduleConfig,
                           exceptions: [SchoolDayException],
                           calendar: Calendar = .current) -> DayTypeResolution {
        ScheduleEngine.resolve(date: date,
                               spec: ScheduleAdapter.spec(from: config),
                               exceptions: ScheduleAdapter.exceptions(from: exceptions),
                               calendar: calendar)
    }

    static func rows(for date: Date,
                     config: ScheduleConfig,
                     commitments: [Commitment],
                     exceptions: [SchoolDayException],
                     calendar: Calendar = .current) -> [ScheduleRow] {
        let spec = ScheduleAdapter.spec(from: config)
        let resolved = ScheduleEngine.resolve(date: date,
                                              spec: spec,
                                              exceptions: ScheduleAdapter.exceptions(from: exceptions),
                                              calendar: calendar)
        guard resolved.isSchoolDay, let index = resolved.dayTypeIndex else { return [] }

        var rows: [ScheduleRow] = []
        for commitment in commitments {
            for slot in commitment.slots {
                let matches: Bool
                switch spec.system {
                case .weekly: matches = slot.weekday == index
                case .abRotation, .cycle: matches = slot.dayTypeIndex == index
                }
                if matches {
                    let id = "\(commitment.name)-\(slot.startMinutes)-\(slot.endMinutes)"
                    rows.append(ScheduleRow(id: id, commitment: commitment, slot: slot))
                }
            }
        }
        return rows.sorted { $0.startMinutes < $1.startMinutes }
    }
}

enum TimeOfDay {
    static func label(minutes: Int, calendar: Calendar = .current) -> String {
        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60
        let date = calendar.date(from: components) ?? Date()
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    static func nowMinutes(calendar: Calendar = .current) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: .now)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }
}
