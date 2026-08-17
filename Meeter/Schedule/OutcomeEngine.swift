import Foundation

struct CategoryInput {
    var weight: Double
    var earned: Double
    var possible: Double
}

enum OutcomeEngine {
    static func categoryPercent(_ input: CategoryInput) -> Double? {
        input.possible > 0 ? (input.earned / input.possible) * 100 : nil
    }

    static func projectedGrade(_ categories: [CategoryInput]) -> Double? {
        let graded = categories.filter { $0.possible > 0 && $0.weight > 0 }
        let totalWeight = graded.reduce(0.0) { $0 + $1.weight }
        guard totalWeight > 0 else { return nil }
        let weighted = graded.reduce(0.0) { accumulated, category in
            accumulated + (category.earned / category.possible * 100.0) * category.weight
        }
        return weighted / totalWeight
    }

    static func projectedGrade(_ categories: [CategoryInput], addingTo index: Int, points: Double, fraction: Double) -> Double? {
        guard index >= 0, index < categories.count, points > 0 else { return projectedGrade(categories) }
        var adjusted = categories
        adjusted[index].earned += points * fraction
        adjusted[index].possible += points
        return projectedGrade(adjusted)
    }

    static func impact(_ categories: [CategoryInput], addingTo index: Int, points: Double, fraction: Double) -> Double? {
        guard let with = projectedGrade(categories, addingTo: index, points: points, fraction: fraction) else { return nil }
        return with - (projectedGrade(categories) ?? 0)
    }

    static func goalProgress(current: Double?, target: Double) -> Double? {
        guard let current, target > 0 else { return nil }
        return max(0, min(1, current / target))
    }
}
