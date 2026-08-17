import Foundation
import SwiftData

enum GroupRole: String, Codable, CaseIterable, Identifiable {
    case owner
    case organizer
    case member
    case viewer
    case pending

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .owner: return "Owner"
        case .organizer: return "Organizer"
        case .member: return "Member"
        case .viewer: return "Viewer"
        case .pending: return "Pending"
        }
    }

    var rank: Int {
        switch self {
        case .owner: return 3
        case .organizer: return 2
        case .member: return 1
        case .viewer: return 0
        case .pending: return -1
        }
    }

    var canPostReminders: Bool { rank >= GroupRole.organizer.rank }
    var canManage: Bool { rank >= GroupRole.organizer.rank }

    func meets(_ minimum: GroupRole) -> Bool { rank >= minimum.rank }
}

enum GroupKind: String, Codable, CaseIterable, Identifiable {
    case club
    case classGroup
    case sport
    case team
    case study
    case friends
    case family
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .club: return "Club"
        case .classGroup: return "Class"
        case .sport: return "Sport"
        case .team: return "Team"
        case .study: return "Study group"
        case .friends: return "Friends"
        case .family: return "Family"
        case .other: return "Other"
        }
    }

    var defaultSymbol: String {
        switch self {
        case .club: return "person.3.fill"
        case .classGroup: return "book.closed"
        case .sport: return "figure.run"
        case .team: return "sportscourt"
        case .study: return "graduationcap.fill"
        case .friends: return "person.2.fill"
        case .family: return "house.fill"
        case .other: return "star.fill"
        }
    }
}

enum JoinCode {
    static func generate() -> String {
        let letters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        var code = ""
        for _ in 0..<6 {
            code.append(letters.randomElement() ?? "X")
        }
        return code
    }
}

@Model
final class MeetGroup {
    var uuid: String = ""
    var name: String
    var colorHex: String
    var symbolName: String
    var joinCode: String
    var notes: String
    var createdAt: Date
    var commitment: Commitment?
    var kindRaw: String = "club"
    var meetingInfo: String = ""
    var pinnedAnnouncement: String = ""
    var requiresApproval: Bool = false
    var rosterVisible: Bool = true
    var freeBusyShared: Bool = true
    var whoCanPostRaw: String = "member"
    var whoCanAddRaw: String = "organizer"
    var commonGoal: String = ""
    var goalDoneBy: [String] = []
    var lastSeenAt: Date = Date.distantPast
    var serverConfirmed: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \GroupMember.group)
    var members: [GroupMember]

    @Relationship(deleteRule: .cascade, inverse: \GroupMessage.group)
    var messages: [GroupMessage]

    @Relationship(deleteRule: .cascade, inverse: \GroupEvent.group)
    var events: [GroupEvent]

    @Relationship(deleteRule: .cascade, inverse: \GroupInvite.group)
    var invites: [GroupInvite]

    @Relationship(deleteRule: .cascade, inverse: \GroupReminder.group)
    var reminders: [GroupReminder]

    @Relationship(deleteRule: .cascade, inverse: \GroupActivity.group)
    var activities: [GroupActivity]

    init(name: String,
         colorHex: String = "5B7C99",
         symbolName: String = "person.3.fill",
         joinCode: String,
         notes: String = "",
         createdAt: Date = .now,
         commitment: Commitment? = nil) {
        self.name = name
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.joinCode = joinCode
        self.notes = notes
        self.createdAt = createdAt
        self.commitment = commitment
        self.members = []
        self.messages = []
        self.events = []
        self.invites = []
        self.reminders = []
        self.activities = []
    }

    var kind: GroupKind {
        get { GroupKind(rawValue: kindRaw) ?? .club }
        set { kindRaw = newValue.rawValue }
    }

    var whoCanPost: GroupRole {
        get { GroupRole(rawValue: whoCanPostRaw) ?? .member }
        set { whoCanPostRaw = newValue.rawValue }
    }

    var whoCanAdd: GroupRole {
        get { GroupRole(rawValue: whoCanAddRaw) ?? .organizer }
        set { whoCanAddRaw = newValue.rawValue }
    }
}

@Model
final class GroupMember {
    var uuid: String = ""
    var userID: String = ""
    var name: String
    var email: String = ""
    var title: String = ""
    var grade: String = ""
    var roleRaw: String
    var joinedAt: Date
    var didShareSchedule: Bool = false
    var freeMask: Int = 0
    var serverConfirmed: Bool = false
    var needsPush: Bool = false
    var group: MeetGroup?

    init(name: String, role: GroupRole = .member, email: String = "", joinedAt: Date = .now, group: MeetGroup? = nil) {
        self.name = name
        self.email = email
        self.roleRaw = role.rawValue
        self.joinedAt = joinedAt
        self.group = group
    }

    var role: GroupRole {
        get { GroupRole(rawValue: roleRaw) ?? .member }
        set { roleRaw = newValue.rawValue }
    }
}

@Model
final class GroupMessage {
    var uuid: String = ""
    var text: String
    var senderName: String
    var senderEmail: String = ""
    var sentAt: Date
    var isDeleted: Bool = false
    var serverConfirmed: Bool = false
    var group: MeetGroup?

    init(text: String, senderName: String, sentAt: Date = .now, group: MeetGroup? = nil) {
        self.text = text
        self.senderName = senderName
        self.sentAt = sentAt
        self.group = group
    }
}

@Model
final class GroupReminder {
    var uuid: String = ""
    var title: String
    var notes: String = ""
    var dueDate: Date?
    var isAssignment: Bool = false
    var createdByName: String = ""
    var createdByEmail: String = ""
    var createdAt: Date
    var serverConfirmed: Bool = false
    var group: MeetGroup?

    init(title: String,
         notes: String = "",
         dueDate: Date? = nil,
         isAssignment: Bool = false,
         createdByName: String = "",
         createdByEmail: String = "",
         createdAt: Date = .now,
         group: MeetGroup? = nil) {
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.isAssignment = isAssignment
        self.createdByName = createdByName
        self.createdByEmail = createdByEmail
        self.createdAt = createdAt
        self.group = group
    }
}

enum GroupActivityKind: String, Codable {
    case joined
    case message
    case meeting
    case goal
    case freeTime
    case assignment
    case assignmentDone

    var symbol: String {
        switch self {
        case .joined: return "person.fill.badge.plus"
        case .message: return "bubble.left.fill"
        case .meeting: return "calendar"
        case .goal: return "target"
        case .freeTime: return "calendar.badge.clock"
        case .assignment: return "doc.text.fill"
        case .assignmentDone: return "checkmark.seal.fill"
        }
    }
}

enum GroupActivityLog {
    static let keepCount = 8

    static func prune(_ group: MeetGroup, context: ModelContext) {
        let sorted = group.activities.sorted { $0.createdAt > $1.createdAt }
        guard sorted.count > keepCount else { return }
        for stale in sorted.dropFirst(keepCount) { context.delete(stale) }
    }
}

@Model
final class GroupActivity {
    var kindRaw: String
    var summary: String
    var createdAt: Date
    var createdByEmail: String = ""
    var group: MeetGroup?

    init(kind: GroupActivityKind, summary: String, createdAt: Date = .now, createdByEmail: String = "", group: MeetGroup? = nil) {
        self.kindRaw = kind.rawValue
        self.summary = summary
        self.createdAt = createdAt
        self.createdByEmail = createdByEmail
        self.group = group
    }

    var kind: GroupActivityKind { GroupActivityKind(rawValue: kindRaw) ?? .message }
}

@Model
final class GroupEvent {
    var uuid: String = ""
    var title: String
    var date: Date
    var createdByEmail: String = ""
    var serverConfirmed: Bool = false
    var group: MeetGroup?

    init(title: String, date: Date, group: MeetGroup? = nil) {
        self.title = title
        self.date = date
        self.group = group
    }
}

@Model
final class GroupInvite {
    var uuid: String = ""
    var email: String
    var invitedAt: Date
    var serverConfirmed: Bool = false
    var group: MeetGroup?

    init(email: String, invitedAt: Date = .now, group: MeetGroup? = nil) {
        self.email = email
        self.invitedAt = invitedAt
        self.group = group
    }
}
