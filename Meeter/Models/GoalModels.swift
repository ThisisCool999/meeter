import Foundation
import SwiftData

enum GoalKind: String, Codable, CaseIterable, Identifiable {
    case courseGrade
    case gpa
    case honorRoll
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .courseGrade: return "Course grade"
        case .gpa: return "GPA"
        case .honorRoll: return "Honor roll"
        case .custom: return "Custom"
        }
    }

    var needsTarget: Bool {
        switch self {
        case .courseGrade, .gpa: return true
        case .honorRoll, .custom: return false
        }
    }

    var needsCourse: Bool { self == .courseGrade }
}

enum GoalImportance: String, Codable, CaseIterable, Identifiable {
    case high
    case medium
    case low

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .high: return "High"
        case .medium: return "Medium"
        case .low: return "Low"
        }
    }

    var sortRank: Int {
        switch self {
        case .high: return 0
        case .medium: return 1
        case .low: return 2
        }
    }
}

@Model
final class Goal {
    var title: String
    var detail: String
    var kindRaw: String = GoalKind.custom.rawValue
    var importanceRaw: String = GoalImportance.medium.rawValue
    var targetValue: Double?
    var linkedCommitment: Commitment?
    var targetDate: Date?
    var isDone: Bool
    var colorHex: String
    var createdAt: Date

    init(title: String,
         detail: String = "",
         kind: GoalKind = .custom,
         importance: GoalImportance = .medium,
         targetValue: Double? = nil,
         linkedCommitment: Commitment? = nil,
         targetDate: Date? = nil,
         isDone: Bool = false,
         colorHex: String = "C99A3F",
         createdAt: Date = .now) {
        self.title = title
        self.detail = detail
        self.kindRaw = kind.rawValue
        self.importanceRaw = importance.rawValue
        self.targetValue = targetValue
        self.linkedCommitment = linkedCommitment
        self.targetDate = targetDate
        self.isDone = isDone
        self.colorHex = colorHex
        self.createdAt = createdAt
    }

    var kind: GoalKind {
        get { GoalKind(rawValue: kindRaw) ?? .custom }
        set { kindRaw = newValue.rawValue }
    }

    var importance: GoalImportance {
        get { GoalImportance(rawValue: importanceRaw) ?? .medium }
        set { importanceRaw = newValue.rawValue }
    }
}
