import Foundation

enum MeetingTimeSuggestion {
    static func nextDate(day: Int, block: Int, asOf: Date, calendar: Calendar = .current) -> Date? {
        guard day >= 0, day < AvailabilityGrid.dayCount,
              block >= 0, block < AvailabilityGrid.blockCount else { return nil }
        let targetWeekday = (day + 1) % 7 + 1
        let startMinutes = AvailabilityGrid.blocks[block].startMinutes
        let today = calendar.startOfDay(for: asOf)
        for offset in 0..<8 {
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: today),
                  calendar.component(.weekday, from: dayStart) == targetWeekday,
                  let candidate = calendar.date(byAdding: .minute, value: startMinutes, to: dayStart) else { continue }
            if candidate > asOf { return candidate }
        }
        return nil
    }
}
