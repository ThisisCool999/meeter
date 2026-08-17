import Foundation

enum ScheduleSystem: String, Codable, CaseIterable, Identifiable {
    case weekly
    case abRotation
    case cycle

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .weekly: return "Weekly (same every weekday)"
        case .abRotation: return "A / B rotating days"
        case .cycle: return "Numbered day cycle"
        }
    }
}

enum RecurrenceKind: String, Codable, CaseIterable, Identifiable {
    case none
    case daily
    case weekly
    case schoolDays
    case dayType

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return "Never"
        case .daily: return "Every day"
        case .weekly: return "Every week"
        case .schoolDays: return "Every school day"
        case .dayType: return "Every rotation day"
        }
    }
}

enum CommitmentKind: String, Codable, CaseIterable, Identifiable {
    case course
    case sport
    case club
    case lesson
    case job
    case family
    case service
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .course: return "Class"
        case .sport: return "Sport"
        case .club: return "Club"
        case .lesson: return "Lesson"
        case .job: return "Job"
        case .family: return "Family"
        case .service: return "Service"
        case .other: return "Other"
        }
    }

    var defaultSymbol: String {
        switch self {
        case .course: return "book.closed"
        case .sport: return "figure.run"
        case .club: return "person.3"
        case .lesson: return "music.note"
        case .job: return "briefcase"
        case .family: return "house"
        case .service: return "hands.sparkles"
        case .other: return "star"
        }
    }
}

enum CourseLevel: String, Codable, CaseIterable, Identifiable {
    case regular
    case honors
    case advancedPlacement
    case ib
    case dualEnrollment
    case elective
    case studyHall
    case online
    case offCampus

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .regular: return "Regular"
        case .honors: return "Honors"
        case .advancedPlacement: return "AP"
        case .ib: return "IB"
        case .dualEnrollment: return "Dual Enrollment"
        case .elective: return "Elective"
        case .studyHall: return "Study Hall"
        case .online: return "Online"
        case .offCampus: return "Off Campus"
        }
    }

    var weightBonus: Double {
        switch self {
        case .honors: return 0.5
        case .advancedPlacement, .ib, .dualEnrollment: return 1.0
        default: return 0.0
        }
    }
}

enum StreakGoalKind: String, Codable, CaseIterable, Identifiable {
    case showUp
    case finishDue
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .showUp: return "Just show up"
        case .finishDue: return "Finish what's due"
        case .custom: return "My own goal"
        }
    }
}

enum AppView: String, Codable, CaseIterable, Identifiable {
    case today
    case week
    case todos
    case plan
    case grades
    case streak
    case goals
    case service
    case groups

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .week: return "Week"
        case .todos: return "To-Do"
        case .plan: return "Plan"
        case .grades: return "Grades"
        case .streak: return "Streak"
        case .goals: return "Goals"
        case .service: return "Service"
        case .groups: return "Groups"
        }
    }

    var symbol: String {
        switch self {
        case .today: return "sun.max"
        case .week: return "calendar"
        case .todos: return "checklist"
        case .plan: return "list.bullet.rectangle"
        case .grades: return "graduationcap"
        case .streak: return "leaf"
        case .goals: return "target"
        case .service: return "hands.sparkles"
        case .groups: return "person.3.fill"
        }
    }
}

struct SubjectSwatch: Identifiable, Hashable {
    let id: String
    let name: String
    let hex: String
}

enum SubjectPalette {
    static let defaultHex = "7E9B6F"

    static let swatches: [SubjectSwatch] = [
        SubjectSwatch(id: "clay", name: "Clay", hex: "C9704F"),
        SubjectSwatch(id: "sage", name: "Sage", hex: "7E9B6F"),
        SubjectSwatch(id: "denim", name: "Denim", hex: "5B7C99"),
        SubjectSwatch(id: "plum", name: "Plum", hex: "8A6A86"),
        SubjectSwatch(id: "mustard", name: "Mustard", hex: "C99A3F"),
        SubjectSwatch(id: "teal", name: "Teal", hex: "4F8A82"),
        SubjectSwatch(id: "rose", name: "Rose", hex: "C57F86"),
        SubjectSwatch(id: "moss", name: "Moss", hex: "6E8B5A"),
        SubjectSwatch(id: "rust", name: "Rust", hex: "B5613A"),
        SubjectSwatch(id: "slate", name: "Slate", hex: "6C737A")
    ]

    static let symbols: [String] = [
        "book.closed", "function", "flask", "globe.americas", "paintpalette",
        "music.note", "atom", "pencil.and.ruler", "leaf", "laptopcomputer",
        "theatermasks", "dumbbell", "camera", "hammer", "globe"
    ]
}
