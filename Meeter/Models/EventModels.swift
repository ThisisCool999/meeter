import Foundation
import SwiftData

@Model
final class EventItem {
    var title: String
    var date: Date
    var endDate: Date?
    var isAllDay: Bool
    var location: String
    var notes: String
    var colorHex: String
    var remindMe: Bool
    var leadMinutes: Int
    var isAssessment: Bool = false
    var commitment: Commitment?
    var createdAt: Date

    init(title: String,
         date: Date = .now,
         endDate: Date? = nil,
         isAllDay: Bool = false,
         location: String = "",
         notes: String = "",
         colorHex: String = "4F8A82",
         remindMe: Bool = true,
         leadMinutes: Int = 30,
         isAssessment: Bool = false,
         commitment: Commitment? = nil,
         createdAt: Date = .now) {
        self.title = title
        self.date = date
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.location = location
        self.notes = notes
        self.colorHex = colorHex
        self.remindMe = remindMe
        self.leadMinutes = leadMinutes
        self.isAssessment = isAssessment
        self.commitment = commitment
        self.createdAt = createdAt
    }
}
