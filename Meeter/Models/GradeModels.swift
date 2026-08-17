import Foundation
import SwiftData

@Model
final class GradeCategory {
    var name: String
    var weight: Double
    var commitment: Commitment?

    @Relationship(deleteRule: .cascade, inverse: \GradeEntry.category)
    var entries: [GradeEntry]

    init(name: String, weight: Double = 20, commitment: Commitment? = nil) {
        self.name = name
        self.weight = weight
        self.commitment = commitment
        self.entries = []
    }
}

@Model
final class GradeEntry {
    var name: String
    var pointsEarned: Double
    var pointsPossible: Double
    var category: GradeCategory?

    init(name: String, pointsEarned: Double = 0, pointsPossible: Double = 100, category: GradeCategory? = nil) {
        self.name = name
        self.pointsEarned = pointsEarned
        self.pointsPossible = pointsPossible
        self.category = category
    }
}

enum GradeAdapter {
    static func input(for category: GradeCategory) -> CategoryInput {
        let earned = category.entries.reduce(0.0) { $0 + $1.pointsEarned }
        let possible = category.entries.reduce(0.0) { $0 + $1.pointsPossible }
        return CategoryInput(weight: category.weight, earned: earned, possible: possible)
    }

    static func average(for category: GradeCategory) -> Double? {
        OutcomeEngine.categoryPercent(input(for: category))
    }

    static func projectedGrade(for categories: [GradeCategory]) -> Double? {
        OutcomeEngine.projectedGrade(categories.map(input(for:)))
    }

    static func projectedIfAdded(categories: [GradeCategory],
                                 categoryID: PersistentIdentifier,
                                 points: Double,
                                 fraction: Double) -> Double? {
        let inputs = categories.map(input(for:))
        guard let index = categories.firstIndex(where: { $0.persistentModelID == categoryID }) else {
            return OutcomeEngine.projectedGrade(inputs)
        }
        return OutcomeEngine.projectedGrade(inputs, addingTo: index, points: points, fraction: fraction)
    }

    static func impact(categories: [GradeCategory],
                       categoryID: PersistentIdentifier,
                       points: Double,
                       fraction: Double) -> Double? {
        let inputs = categories.map(input(for:))
        guard let index = categories.firstIndex(where: { $0.persistentModelID == categoryID }) else { return nil }
        return OutcomeEngine.impact(inputs, addingTo: index, points: points, fraction: fraction)
    }
}
