import Foundation
import SwiftData

@Model
final class ScheduleConfig {
    var name: String
    var systemRaw: String
    var cycleLength: Int
    var anchorDate: Date
    var dayTypeNames: [String]
    var weekendsOff: Bool
    var termStart: Date?
    var termEnd: Date?

    init(name: String = "My Schedule",
         system: ScheduleSystem = .weekly,
         cycleLength: Int = 2,
         anchorDate: Date = .now,
         dayTypeNames: [String] = ["A", "B"],
         weekendsOff: Bool = true,
         termStart: Date? = nil,
         termEnd: Date? = nil) {
        self.name = name
        self.systemRaw = system.rawValue
        self.cycleLength = cycleLength
        self.anchorDate = anchorDate
        self.dayTypeNames = dayTypeNames
        self.weekendsOff = weekendsOff
        self.termStart = termStart
        self.termEnd = termEnd
    }

    var system: ScheduleSystem {
        get { ScheduleSystem(rawValue: systemRaw) ?? .weekly }
        set { systemRaw = newValue.rawValue }
    }
}

@Model
final class SchoolDayException {
    var date: Date
    var isSchoolDay: Bool
    var label: String
    var forcedDayTypeIndex: Int?

    init(date: Date,
         isSchoolDay: Bool = false,
         label: String = "No school",
         forcedDayTypeIndex: Int? = nil) {
        self.date = date
        self.isSchoolDay = isSchoolDay
        self.label = label
        self.forcedDayTypeIndex = forcedDayTypeIndex
    }
}

@Model
final class Commitment {
    var name: String
    var kindRaw: String
    var levelRaw: String?
    var teacher: String
    var teacherEmail: String = ""
    var extraHelp: String = ""
    var credits: Double = 1.0
    var room: String
    var colorHex: String
    var symbolName: String
    var notes: String

    @Relationship(deleteRule: .cascade, inverse: \MeetingSlot.commitment)
    var slots: [MeetingSlot]

    @Relationship(deleteRule: .nullify, inverse: \ReminderItem.commitment)
    var reminders: [ReminderItem]

    @Relationship(deleteRule: .cascade, inverse: \MaterialItem.commitment)
    var materials: [MaterialItem]

    init(name: String,
         kind: CommitmentKind = .course,
         level: CourseLevel? = nil,
         teacher: String = "",
         teacherEmail: String = "",
         extraHelp: String = "",
         credits: Double = 1.0,
         room: String = "",
         colorHex: String = SubjectPalette.defaultHex,
         symbolName: String = "book.closed",
         notes: String = "") {
        self.name = name
        self.kindRaw = kind.rawValue
        self.levelRaw = level?.rawValue
        self.teacher = teacher
        self.teacherEmail = teacherEmail
        self.extraHelp = extraHelp
        self.credits = credits
        self.room = room
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.notes = notes
        self.slots = []
        self.reminders = []
        self.materials = []
    }

    var kind: CommitmentKind {
        get { CommitmentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var level: CourseLevel? {
        get { levelRaw.flatMap(CourseLevel.init(rawValue:)) }
        set { levelRaw = newValue?.rawValue }
    }
}

@Model
final class MeetingSlot {
    var weekday: Int?
    var dayTypeIndex: Int?
    var startMinutes: Int
    var endMinutes: Int
    var roomOverride: String?
    var commitment: Commitment?

    init(weekday: Int? = nil,
         dayTypeIndex: Int? = nil,
         startMinutes: Int = 8 * 60,
         endMinutes: Int = 9 * 60,
         roomOverride: String? = nil,
         commitment: Commitment? = nil) {
        self.weekday = weekday
        self.dayTypeIndex = dayTypeIndex
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
        self.roomOverride = roomOverride
        self.commitment = commitment
    }
}

@Model
final class ReminderItem {
    var title: String
    var notes: String
    var dueDate: Date?
    var isDone: Bool
    var completedAt: Date?
    var createdAt: Date
    var leadOffsetsMinutes: [Int]
    var commitment: Commitment?
    var gradeCategory: GradeCategory?
    var pointsPossible: Double?
    var sourceGroupReminderUUID: String = ""
    var sourceGroupName: String = ""
    var sourceRecurringUUID: String = ""
    var snoozeUntil: Date?
    var inPlan: Bool = false
    var planOrder: Int = 0

    init(title: String,
         notes: String = "",
         dueDate: Date? = nil,
         isDone: Bool = false,
         completedAt: Date? = nil,
         createdAt: Date = .now,
         leadOffsetsMinutes: [Int] = [12 * 60],
         commitment: Commitment? = nil,
         gradeCategory: GradeCategory? = nil,
         pointsPossible: Double? = nil) {
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.isDone = isDone
        self.completedAt = completedAt
        self.createdAt = createdAt
        self.leadOffsetsMinutes = leadOffsetsMinutes
        self.commitment = commitment
        self.gradeCategory = gradeCategory
        self.pointsPossible = pointsPossible
    }
}

@Model
final class DayRecord {
    var date: Date
    var didShowUp: Bool
    var tasksCompleted: Int
    var tasksDue: Int
    var markedDayOff: Bool
    var usedFreeze: Bool

    init(date: Date,
         didShowUp: Bool = false,
         tasksCompleted: Int = 0,
         tasksDue: Int = 0,
         markedDayOff: Bool = false,
         usedFreeze: Bool = false) {
        self.date = date
        self.didShowUp = didShowUp
        self.tasksCompleted = tasksCompleted
        self.tasksDue = tasksDue
        self.markedDayOff = markedDayOff
        self.usedFreeze = usedFreeze
    }
}

@Model
final class AppSettings {
    var greetingName: String
    var userEmail: String = ""
    var selectedThemeRaw: String
    var gamificationEnabled: Bool
    var mascotEnabled: Bool
    var reducedMotion: Bool
    var useDyslexiaFont: Bool
    var highContrast: Bool
    var defaultViewRaw: String
    var studyHour: Int
    var studyMinute: Int
    var streakGoalRaw: String
    var customGoalDaysPerWeek: Int
    var freezesPerMonth: Int
    var hasOnboarded: Bool = false
    var hasSeenTutorial: Bool = false
    var blockedEmails: [String] = []
    var dismissedGroupReminderUUIDs: [String] = []
    var pendingDeletions: [String] = []
    var userID: String = ""
    var blockedIDsRaw: String = ""
    var seededDecks: Bool = false
    var seededDeckVersion: Int = 0
    var showVibe: Bool = true
    var soundEffects: Bool = true
    var soloBotCount: Int = 2

    init(greetingName: String = "",
         userEmail: String = "",
         selectedTheme: ThemeID = .latte,
         gamificationEnabled: Bool = true,
         mascotEnabled: Bool = true,
         reducedMotion: Bool = false,
         useDyslexiaFont: Bool = false,
         highContrast: Bool = false,
         defaultView: AppView = .today,
         studyHour: Int = 17,
         studyMinute: Int = 0,
         streakGoal: StreakGoalKind = .finishDue,
         customGoalDaysPerWeek: Int = 5,
         freezesPerMonth: Int = 2,
         hasOnboarded: Bool = false) {
        self.greetingName = greetingName
        self.userEmail = userEmail
        self.selectedThemeRaw = selectedTheme.rawValue
        self.gamificationEnabled = gamificationEnabled
        self.mascotEnabled = mascotEnabled
        self.reducedMotion = reducedMotion
        self.useDyslexiaFont = useDyslexiaFont
        self.highContrast = highContrast
        self.defaultViewRaw = defaultView.rawValue
        self.studyHour = studyHour
        self.studyMinute = studyMinute
        self.streakGoalRaw = streakGoal.rawValue
        self.customGoalDaysPerWeek = customGoalDaysPerWeek
        self.freezesPerMonth = freezesPerMonth
        self.hasOnboarded = hasOnboarded
    }

    var selectedTheme: ThemeID {
        get { ThemeID(rawValue: selectedThemeRaw) ?? .latte }
        set { selectedThemeRaw = newValue.rawValue }
    }

    var defaultView: AppView {
        get { AppView(rawValue: defaultViewRaw) ?? .today }
        set { defaultViewRaw = newValue.rawValue }
    }

    var streakGoal: StreakGoalKind {
        get { StreakGoalKind(rawValue: streakGoalRaw) ?? .finishDue }
        set { streakGoalRaw = newValue.rawValue }
    }

    var localUserID: String {
        userID.isEmpty ? "local-me" : userID
    }

    var displayName: String {
        greetingName.isEmpty ? "You" : greetingName
    }

    var blockedIDs: [String] {
        blockedIDsRaw.split(separator: ",").map(String.init)
    }
}
