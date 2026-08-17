import Foundation

enum AvailabilityPlanner {
    static func freeMaskFromSchedule(config: ScheduleConfig?,
                                     commitments: [Commitment],
                                     exceptions: [SchoolDayException],
                                     asOf: Date = .now,
                                     calendar: Calendar = .current) -> Int {
        guard let config else { return AvailabilityGrid.allFreeMask }
        var mask = AvailabilityGrid.allFreeMask
        let today = calendar.startOfDay(for: asOf)
        for offset in 0..<7 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let day = mondayIndex(for: date, calendar: calendar)
            let rows = SchedulePlanner.rows(for: date, config: config, commitments: commitments, exceptions: exceptions)
            for row in rows {
                for (blockIndex, block) in AvailabilityGrid.blocks.enumerated() {
                    if row.startMinutes < block.endMinutes && row.endMinutes > block.startMinutes {
                        mask = AvailabilityGrid.setBusy(mask, day: day, block: blockIndex)
                    }
                }
            }
        }
        return mask
    }

    private static func mondayIndex(for date: Date, calendar: Calendar) -> Int {
        let weekday = calendar.component(.weekday, from: date)
        return (weekday + 5) % 7
    }
}
