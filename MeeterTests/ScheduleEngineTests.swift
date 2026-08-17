import XCTest
@testable import Meeter

final class ScheduleEngineTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        return calendar
    }

    private func day(_ year: Int, _ month: Int, _ dayOfMonth: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = dayOfMonth
        return calendar.date(from: components)!
    }

    private func abSpec(anchor: Date) -> ScheduleSpec {
        ScheduleSpec(system: .abRotation, cycleLength: 2, anchorDate: anchor, dayTypeNames: ["A", "B"], weekendsOff: true)
    }

    func testRotationSkipsWeekend() {
        let monday = day(2026, 1, 5)
        let spec = abSpec(anchor: monday)
        XCTAssertEqual(ScheduleEngine.resolve(date: day(2026, 1, 5), spec: spec, exceptions: [], calendar: calendar).dayTypeName, "A")
        XCTAssertEqual(ScheduleEngine.resolve(date: day(2026, 1, 6), spec: spec, exceptions: [], calendar: calendar).dayTypeName, "B")
        XCTAssertEqual(ScheduleEngine.resolve(date: day(2026, 1, 7), spec: spec, exceptions: [], calendar: calendar).dayTypeName, "A")
        XCTAssertFalse(ScheduleEngine.resolve(date: day(2026, 1, 10), spec: spec, exceptions: [], calendar: calendar).isSchoolDay)
        XCTAssertEqual(ScheduleEngine.resolve(date: day(2026, 1, 12), spec: spec, exceptions: [], calendar: calendar).dayTypeName, "B")
    }

    func testHolidayShiftsRotation() {
        let monday = day(2026, 1, 5)
        let spec = abSpec(anchor: monday)
        let holiday = [DayExceptionSpec(date: day(2026, 1, 6), isSchoolDay: false, forcedDayTypeIndex: nil)]
        XCTAssertEqual(ScheduleEngine.resolve(date: day(2026, 1, 7), spec: spec, exceptions: holiday, calendar: calendar).dayTypeName, "B")
    }

    func testWeeklyUsesWeekday() {
        let spec = ScheduleSpec(system: .weekly, cycleLength: 2, anchorDate: day(2026, 1, 5), dayTypeNames: [], weekendsOff: true)
        let wednesday = ScheduleEngine.resolve(date: day(2026, 1, 7), spec: spec, exceptions: [], calendar: calendar)
        XCTAssertTrue(wednesday.isSchoolDay)
        XCTAssertEqual(wednesday.dayTypeIndex, 4)
    }

    func testRotationStableAcrossDSTBoundary() {
        let spec = abSpec(anchor: day(2026, 3, 2))
        XCTAssertEqual(ScheduleEngine.resolve(date: day(2026, 3, 6), spec: spec, exceptions: [], calendar: calendar).dayTypeName, "A")
        XCTAssertEqual(ScheduleEngine.resolve(date: day(2026, 3, 9), spec: spec, exceptions: [], calendar: calendar).dayTypeName, "B")
    }
}
