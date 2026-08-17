import Foundation
import SwiftData

@Model
final class RecurringReminder {
    var uuid: String = ""
    var title: String
    var notes: String
    var kindRaw: String
    var weekday: Int?
    var dayTypeIndex: Int?
    var hour: Int
    var minute: Int
    var leadOffsetsMinutes: [Int]
    var commitment: Commitment?
    var isActive: Bool
    var createdAt: Date
    var generatedKeys: [String]

    init(title: String,
         notes: String = "",
         kind: RecurrenceKind = .weekly,
         weekday: Int? = nil,
         dayTypeIndex: Int? = nil,
         hour: Int = 17,
         minute: Int = 0,
         leadOffsetsMinutes: [Int] = [12 * 60],
         commitment: Commitment? = nil,
         isActive: Bool = true,
         createdAt: Date = .now) {
        self.uuid = UUID().uuidString.lowercased()
        self.title = title
        self.notes = notes
        self.kindRaw = kind.rawValue
        self.weekday = weekday
        self.dayTypeIndex = dayTypeIndex
        self.hour = hour
        self.minute = minute
        self.leadOffsetsMinutes = leadOffsetsMinutes
        self.commitment = commitment
        self.isActive = isActive
        self.createdAt = createdAt
        self.generatedKeys = []
    }

    var kind: RecurrenceKind {
        get { RecurrenceKind(rawValue: kindRaw) ?? .weekly }
        set { kindRaw = newValue.rawValue }
    }
}
