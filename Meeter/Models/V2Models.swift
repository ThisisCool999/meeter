import Foundation
import SwiftData

@Model
final class MaterialItem {
    var name: String
    var isObtained: Bool
    var notes: String
    var createdAt: Date
    var commitment: Commitment?

    init(name: String,
         isObtained: Bool = false,
         notes: String = "",
         createdAt: Date = .now,
         commitment: Commitment? = nil) {
        self.name = name
        self.isObtained = isObtained
        self.notes = notes
        self.createdAt = createdAt
        self.commitment = commitment
    }
}

@Model
final class ServiceEntry {
    var activity: String
    var organization: String
    var date: Date
    var hours: Double
    var category: String
    var notes: String
    var commitment: Commitment?
    var createdAt: Date

    init(activity: String,
         organization: String = "",
         date: Date = .now,
         hours: Double = 1.0,
         category: String = "Community",
         notes: String = "",
         commitment: Commitment? = nil,
         createdAt: Date = .now) {
        self.activity = activity
        self.organization = organization
        self.date = date
        self.hours = hours
        self.category = category
        self.notes = notes
        self.commitment = commitment
        self.createdAt = createdAt
    }
}
