import Foundation

enum GoalAdapter {
    static let honorRollGPA = 3.5

    static func currentValue(for goal: Goal, courses: [Commitment], allCategories: [GradeCategory]) -> Double? {
        func categories(_ course: Commitment) -> [GradeCategory] {
            allCategories.filter { $0.commitment?.persistentModelID == course.persistentModelID }
        }
        switch goal.kind {
        case .courseGrade:
            guard let course = goal.linkedCommitment else { return nil }
            return GradeAdapter.projectedGrade(for: categories(course))
        case .gpa, .honorRoll:
            let grades = courses.map {
                CourseGrade(percent: GradeAdapter.projectedGrade(for: categories($0)),
                            weightBonus: $0.level?.weightBonus ?? 0)
            }
            return GPAEngine.weightedGPA(grades)
        case .custom:
            return nil
        }
    }

    static func target(for goal: Goal) -> Double? {
        switch goal.kind {
        case .courseGrade, .gpa: return goal.targetValue
        case .honorRoll: return honorRollGPA
        case .custom: return nil
        }
    }

    static func progress(for goal: Goal, courses: [Commitment], allCategories: [GradeCategory]) -> Double? {
        guard let target = target(for: goal) else { return nil }
        let current = currentValue(for: goal, courses: courses, allCategories: allCategories)
        return OutcomeEngine.goalProgress(current: current, target: target)
    }
}
