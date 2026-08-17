import XCTest
@testable import Meeter

private func fixedCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
    return calendar
}

private func makeDay(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 9) -> Date {
    var components = DateComponents()
    components.year = year
    components.month = month
    components.day = day
    components.hour = hour
    return fixedCalendar().date(from: components)!
}

final class OutcomeEngineTests: XCTestCase {
    func testCategoryPercent() {
        XCTAssertEqual(OutcomeEngine.categoryPercent(CategoryInput(weight: 1, earned: 45, possible: 50)), 90)
        XCTAssertNil(OutcomeEngine.categoryPercent(CategoryInput(weight: 1, earned: 0, possible: 0)))
    }

    func testProjectedGradeRenormalizesOverGradedCategories() {
        let categories = [
            CategoryInput(weight: 60, earned: 90, possible: 100),
            CategoryInput(weight: 40, earned: 80, possible: 100)
        ]
        XCTAssertEqual(OutcomeEngine.projectedGrade(categories)!, 86, accuracy: 0.001)
    }

    func testUngradedCategoryIgnored() {
        let categories = [
            CategoryInput(weight: 50, earned: 90, possible: 100),
            CategoryInput(weight: 50, earned: 0, possible: 0)
        ]
        XCTAssertEqual(OutcomeEngine.projectedGrade(categories)!, 90, accuracy: 0.001)
    }

    func testNoDataReturnsNil() {
        XCTAssertNil(OutcomeEngine.projectedGrade([]))
        XCTAssertNil(OutcomeEngine.projectedGrade([CategoryInput(weight: 50, earned: 0, possible: 0)]))
    }

    func testImpactOfCompletingTask() {
        let categories = [
            CategoryInput(weight: 50, earned: 45, possible: 50),
            CategoryInput(weight: 50, earned: 40, possible: 50)
        ]
        XCTAssertEqual(OutcomeEngine.projectedGrade(categories, addingTo: 1, points: 50, fraction: 1.0)!, 90, accuracy: 0.001)
        XCTAssertEqual(OutcomeEngine.impact(categories, addingTo: 1, points: 50, fraction: 1.0)!, 5, accuracy: 0.001)
    }

    func testGoalProgressClamps() {
        XCTAssertEqual(OutcomeEngine.goalProgress(current: 85, target: 90)!, 85.0 / 90.0, accuracy: 0.0001)
        XCTAssertEqual(OutcomeEngine.goalProgress(current: 95, target: 90)!, 1.0, accuracy: 0.0001)
        XCTAssertNil(OutcomeEngine.goalProgress(current: nil, target: 90))
        XCTAssertNil(OutcomeEngine.goalProgress(current: 80, target: 0))
    }
}

final class GPAEngineTests: XCTestCase {
    func testPointsAndLetterBoundaries() {
        XCTAssertEqual(GPAEngine.gpaPoints(forPercent: 93), 4.0)
        XCTAssertEqual(GPAEngine.gpaPoints(forPercent: 92.9), 3.7)
        XCTAssertEqual(GPAEngine.gpaPoints(forPercent: 59), 0.0)
        XCTAssertEqual(GPAEngine.letter(forPercent: 90), "A-")
        XCTAssertEqual(GPAEngine.letter(forPercent: 100), "A")
        XCTAssertEqual(GPAEngine.letter(forPercent: 0), "F")
    }

    func testWeightedVsUnweighted() {
        let courses = [
            CourseGrade(percent: 95, weightBonus: 0),
            CourseGrade(percent: 85, weightBonus: 1.0)
        ]
        XCTAssertEqual(GPAEngine.unweightedGPA(courses)!, 3.5, accuracy: 0.001)
        XCTAssertEqual(GPAEngine.weightedGPA(courses)!, 4.0, accuracy: 0.001)
    }

    func testAveragesGradedCoursesEquallyAndExcludesUngraded() {
        let courses = [
            CourseGrade(percent: 95, weightBonus: 0),
            CourseGrade(percent: 75, weightBonus: 0),
            CourseGrade(percent: nil, weightBonus: 0)
        ]
        XCTAssertEqual(GPAEngine.unweightedGPA(courses)!, 3.0, accuracy: 0.001)
        XCTAssertNil(GPAEngine.unweightedGPA([]))
    }

    func testWeightBonusClamped() {
        let courses = [CourseGrade(percent: 90, weightBonus: 5.0)]
        XCTAssertEqual(GPAEngine.weightedGPA(courses)!, 3.7 + 1.5, accuracy: 0.001)
    }
}

final class ConflictDetectorTests: XCTestCase {
    func testFindsAndSortsConflicts() {
        let calendar = fixedCalendar()
        let occurrences = [
            AssessmentOccurrence(date: makeDay(2026, 3, 10, 9), title: "Bio Test"),
            AssessmentOccurrence(date: makeDay(2026, 3, 10, 14), title: "Algebra Quiz"),
            AssessmentOccurrence(date: makeDay(2026, 3, 12, 9), title: "History Essay"),
            AssessmentOccurrence(date: makeDay(2026, 3, 15, 8), title: "Chem Lab"),
            AssessmentOccurrence(date: makeDay(2026, 3, 15, 10), title: "Eng Test"),
            AssessmentOccurrence(date: makeDay(2026, 3, 15, 13), title: "Span Quiz")
        ]
        let conflicts = ConflictDetector.conflicts(occurrences, calendar: calendar)
        XCTAssertEqual(conflicts.count, 2)
        XCTAssertEqual(conflicts[0].titles, ["Algebra Quiz", "Bio Test"])
        XCTAssertEqual(conflicts[1].titles.count, 3)
        XCTAssertEqual(ConflictDetector.conflicts(occurrences, calendar: calendar, threshold: 3).count, 1)
        XCTAssertTrue(ConflictDetector.conflicts([], calendar: calendar).isEmpty)
    }
}

final class ICSParserTests: XCTestCase {
    func testAllDayExclusiveEndAndKeywords() {
        let ics = """
        BEGIN:VCALENDAR
        BEGIN:VEVENT
        DTSTART;VALUE=DATE:20251124
        DTEND;VALUE=DATE:20251129
        SUMMARY:Thanksgiving Break
        END:VEVENT
        BEGIN:VEVENT
        DTSTART;VALUE=DATE:20251010
        SUMMARY:Picture Day
        END:VEVENT
        END:VCALENDAR
        """
        let events = ICSParser.parse(ics)
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events[0].days.count, 5)
        XCTAssertEqual(events[0].days.last, ICSDay(year: 2025, month: 11, day: 28))
        XCTAssertTrue(ICSParser.looksLikeNoSchool(events[0].summary))
        XCTAssertFalse(ICSParser.looksLikeNoSchool(events[1].summary))
    }

    func testFoldingAndEmpty() {
        let folded = "BEGIN:VCALENDAR\nBEGIN:VEVENT\nDTSTART;VALUE=DATE:20250301\nSUMMARY:Spring\n  Break\nEND:VEVENT\nEND:VCALENDAR"
        XCTAssertEqual(ICSParser.parse(folded).first?.summary, "Spring Break")
        XCTAssertTrue(ICSParser.parse("").isEmpty)
    }

    func testRejectsInvalidDate() {
        XCTAssertNil(ICSParser.day(from: "20260230"))
        XCTAssertNil(ICSParser.day(from: "20261301"))
        XCTAssertEqual(ICSParser.day(from: "20260228"), ICSDay(year: 2026, month: 2, day: 28))
    }
}

final class AvailabilityGridTests: XCTestCase {
    func testMaskBasics() {
        XCTAssertEqual(AvailabilityGrid.cellCount, 28)
        let all = AvailabilityGrid.allFreeMask
        XCTAssertTrue(AvailabilityGrid.isFree(all, day: 0, block: 1))
        let busy = AvailabilityGrid.setBusy(all, day: 0, block: 1)
        XCTAssertFalse(AvailabilityGrid.isFree(busy, day: 0, block: 1))
        XCTAssertTrue(AvailabilityGrid.isFree(AvailabilityGrid.toggled(busy, day: 0, block: 1), day: 0, block: 1))
    }

    func testCommonFreeIntersects() {
        let all = AvailabilityGrid.allFreeMask
        let a = AvailabilityGrid.setBusy(all, day: 1, block: 2)
        let b = AvailabilityGrid.setBusy(all, day: 1, block: 3)
        let common = AvailabilityGrid.commonFree([a, b])
        XCTAssertFalse(AvailabilityGrid.isFree(common, day: 1, block: 2))
        XCTAssertFalse(AvailabilityGrid.isFree(common, day: 1, block: 3))
        XCTAssertTrue(AvailabilityGrid.isFree(common, day: 2, block: 3))
        XCTAssertEqual(AvailabilityGrid.commonFree([]), 0)
    }

    func testMeetableFiltering() {
        XCTAssertFalse(AvailabilityGrid.isMeetable(day: 0, block: 1))
        XCTAssertTrue(AvailabilityGrid.isMeetable(day: 0, block: 2))
        XCTAssertFalse(AvailabilityGrid.isMeetable(day: 5, block: 0))
        XCTAssertEqual(AvailabilityGrid.meetableFreeCells(AvailabilityGrid.allFreeMask).count, 16)
    }
}

final class StreakEngineTests: XCTestCase {
    private func weeklySpec() -> ScheduleSpec {
        ScheduleSpec(system: .weekly, cycleLength: 2, anchorDate: makeDay(2026, 1, 5), dayTypeNames: [], weekendsOff: true)
    }

    func testCurrentStreakCountsConsecutiveSchoolDays() {
        let calendar = fixedCalendar()
        let outcomes = [
            DayOutcome(date: makeDay(2026, 1, 5), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 6), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 7), didShowUp: true, markedDayOff: false)
        ]
        let result = StreakEngine.compute(outcomes: outcomes, spec: weeklySpec(), exceptions: [],
                                          asOf: makeDay(2026, 1, 7), freezesAvailable: 0, calendar: calendar)
        XCTAssertEqual(result.current, 3)
        XCTAssertEqual(result.lifetimeDaysShownUp, 3)
    }

    func testFreezeBridgesAMissedDay() {
        let calendar = fixedCalendar()
        let outcomes = [
            DayOutcome(date: makeDay(2026, 1, 5), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 6), didShowUp: false, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 7), didShowUp: true, markedDayOff: false)
        ]
        let withFreeze = StreakEngine.compute(outcomes: outcomes, spec: weeklySpec(), exceptions: [],
                                              asOf: makeDay(2026, 1, 7), freezesAvailable: 1, calendar: calendar)
        XCTAssertEqual(withFreeze.current, 2)
        let withoutFreeze = StreakEngine.compute(outcomes: outcomes, spec: weeklySpec(), exceptions: [],
                                                 asOf: makeDay(2026, 1, 7), freezesAvailable: 0, calendar: calendar)
        XCTAssertEqual(withoutFreeze.current, 1)
    }

    func testDayOffDoesNotBreakStreak() {
        let calendar = fixedCalendar()
        let outcomes = [
            DayOutcome(date: makeDay(2026, 1, 5), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 6), didShowUp: false, markedDayOff: true),
            DayOutcome(date: makeDay(2026, 1, 7), didShowUp: true, markedDayOff: false)
        ]
        let result = StreakEngine.compute(outcomes: outcomes, spec: weeklySpec(), exceptions: [],
                                          asOf: makeDay(2026, 1, 7), freezesAvailable: 0, calendar: calendar)
        XCTAssertEqual(result.current, 2)
    }

    func testInProgressTodayDoesNotBreakStreak() {
        let calendar = fixedCalendar()
        let outcomes = [
            DayOutcome(date: makeDay(2026, 1, 5), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 6), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 7), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 8), didShowUp: false, markedDayOff: false)
        ]
        let result = StreakEngine.compute(outcomes: outcomes, spec: weeklySpec(), exceptions: [],
                                          asOf: makeDay(2026, 1, 8), freezesAvailable: 0, calendar: calendar)
        XCTAssertEqual(result.current, 3)
    }

    func testLongestRunTracksHistoricalBest() {
        let calendar = fixedCalendar()
        let outcomes = [
            DayOutcome(date: makeDay(2026, 1, 5), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 6), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 7), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 8), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 9), didShowUp: false, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 12), didShowUp: true, markedDayOff: false),
            DayOutcome(date: makeDay(2026, 1, 13), didShowUp: true, markedDayOff: false)
        ]
        let result = StreakEngine.compute(outcomes: outcomes, spec: weeklySpec(), exceptions: [],
                                          asOf: makeDay(2026, 1, 13), freezesAvailable: 0, calendar: calendar)
        XCTAssertEqual(result.current, 2)
        XCTAssertEqual(result.longest, 4)
        XCTAssertEqual(result.lifetimeDaysShownUp, 6)
    }
}

final class MeetingTimeSuggestionTests: XCTestCase {
    func testMapsCellToNextFutureDateTime() {
        let calendar = fixedCalendar()
        let monday = makeDay(2026, 1, 5, 9)
        XCTAssertEqual(MeetingTimeSuggestion.nextDate(day: 2, block: 2, asOf: monday, calendar: calendar),
                       makeDay(2026, 1, 7, 15))
        XCTAssertEqual(MeetingTimeSuggestion.nextDate(day: 0, block: 3, asOf: monday, calendar: calendar),
                       makeDay(2026, 1, 5, 18))
        XCTAssertEqual(MeetingTimeSuggestion.nextDate(day: 0, block: 0, asOf: monday, calendar: calendar),
                       makeDay(2026, 1, 12, 6))
        XCTAssertNil(MeetingTimeSuggestion.nextDate(day: 9, block: 0, asOf: monday, calendar: calendar))
    }
}

final class RecurrenceEngineTests: XCTestCase {
    private func weeklySpec() -> ScheduleSpec {
        ScheduleSpec(system: .weekly, cycleLength: 2, anchorDate: makeDay(2026, 1, 5),
                     dayTypeNames: [], weekendsOff: true)
    }

    private func abSpec() -> ScheduleSpec {
        ScheduleSpec(system: .abRotation, cycleLength: 2, anchorDate: makeDay(2026, 1, 5),
                     dayTypeNames: ["A", "B"], weekendsOff: true)
    }

    func testWeeklyHitsEachMondayAtTheChosenTime() {
        let calendar = fixedCalendar()
        let dates = RecurrenceEngine.occurrences(kind: .weekly, weekday: 2, dayTypeIndex: nil,
                                                 hour: 17, minute: 0, from: makeDay(2026, 1, 5), days: 14,
                                                 spec: weeklySpec(), exceptions: [], calendar: calendar)
        XCTAssertEqual(dates, [makeDay(2026, 1, 5, 17), makeDay(2026, 1, 12, 17)])
    }

    func testDailyHitsEveryCalendarDay() {
        let calendar = fixedCalendar()
        let dates = RecurrenceEngine.occurrences(kind: .daily, weekday: nil, dayTypeIndex: nil,
                                                 hour: 8, minute: 30, from: makeDay(2026, 1, 5), days: 3,
                                                 spec: weeklySpec(), exceptions: [], calendar: calendar)
        XCTAssertEqual(dates.count, 3)
        XCTAssertEqual(calendar.component(.hour, from: dates[0]), 8)
        XCTAssertEqual(calendar.component(.minute, from: dates[0]), 30)
    }

    func testSchoolDaysSkipsWeekends() {
        let calendar = fixedCalendar()
        let dates = RecurrenceEngine.occurrences(kind: .schoolDays, weekday: nil, dayTypeIndex: nil,
                                                 hour: 15, minute: 0, from: makeDay(2026, 1, 5), days: 7,
                                                 spec: abSpec(), exceptions: [], calendar: calendar)
        XCTAssertEqual(dates.count, 5)
    }

    func testDayTypeHitsOnlyADays() {
        let calendar = fixedCalendar()
        let dates = RecurrenceEngine.occurrences(kind: .dayType, weekday: nil, dayTypeIndex: 0,
                                                 hour: 15, minute: 0, from: makeDay(2026, 1, 5), days: 10,
                                                 spec: abSpec(), exceptions: [], calendar: calendar)
        XCTAssertEqual(dates, [makeDay(2026, 1, 5, 15), makeDay(2026, 1, 7, 15),
                               makeDay(2026, 1, 9, 15), makeDay(2026, 1, 13, 15)])
    }

    func testNoneProducesNothing() {
        let calendar = fixedCalendar()
        let dates = RecurrenceEngine.occurrences(kind: .none, weekday: 2, dayTypeIndex: nil,
                                                 hour: 9, minute: 0, from: makeDay(2026, 1, 5), days: 14,
                                                 spec: weeklySpec(), exceptions: [], calendar: calendar)
        XCTAssertTrue(dates.isEmpty)
    }
}
