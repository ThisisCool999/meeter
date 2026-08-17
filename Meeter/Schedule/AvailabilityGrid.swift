import Foundation

struct DayBlock {
    let short: String
    let long: String
    let startMinutes: Int
    let endMinutes: Int
}

enum AvailabilityGrid {
    static let weekdayShort = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    static let weekdayLong = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    static let blocks: [DayBlock] = [
        DayBlock(short: "Early", long: "Before school", startMinutes: 6 * 60, endMinutes: 8 * 60),
        DayBlock(short: "School", long: "School hours", startMinutes: 8 * 60, endMinutes: 15 * 60),
        DayBlock(short: "After", long: "After school", startMinutes: 15 * 60, endMinutes: 18 * 60),
        DayBlock(short: "Evening", long: "Evening", startMinutes: 18 * 60, endMinutes: 22 * 60)
    ]

    static var dayCount: Int { weekdayShort.count }
    static var blockCount: Int { blocks.count }
    static var cellCount: Int { dayCount * blockCount }
    static var allFreeMask: Int { (1 << cellCount) - 1 }

    static func index(day: Int, block: Int) -> Int { day * blockCount + block }

    static func isFree(_ mask: Int, day: Int, block: Int) -> Bool {
        mask & (1 << index(day: day, block: block)) != 0
    }

    static func toggled(_ mask: Int, day: Int, block: Int) -> Int {
        mask ^ (1 << index(day: day, block: block))
    }

    static func setBusy(_ mask: Int, day: Int, block: Int) -> Int {
        mask & ~(1 << index(day: day, block: block))
    }

    static func commonFree(_ masks: [Int]) -> Int {
        guard !masks.isEmpty else { return 0 }
        return masks.reduce(allFreeMask) { $0 & $1 }
    }

    static func freeCells(_ mask: Int) -> [(day: Int, block: Int)] {
        var cells: [(day: Int, block: Int)] = []
        for day in 0..<dayCount {
            for block in 0..<blockCount where isFree(mask, day: day, block: block) {
                cells.append((day, block))
            }
        }
        return cells
    }

    static func isMeetable(day: Int, block: Int) -> Bool {
        if day >= 5 { return block != 0 }
        return block >= 2
    }

    static func meetableFreeCells(_ mask: Int) -> [(day: Int, block: Int)] {
        freeCells(mask).filter { isMeetable(day: $0.day, block: $0.block) }
    }

    static func label(day: Int, block: Int) -> String {
        guard day >= 0, day < weekdayShort.count, block >= 0, block < blocks.count else { return "" }
        return "\(weekdayShort[day]) · \(blocks[block].long)"
    }
}
