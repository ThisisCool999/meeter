import Foundation

struct CourseGrade {
    var percent: Double?
    var weightBonus: Double
}

enum GPAEngine {
    static func gpaPoints(forPercent percent: Double) -> Double {
        switch percent {
        case 93...: return 4.0
        case 90..<93: return 3.7
        case 87..<90: return 3.3
        case 83..<87: return 3.0
        case 80..<83: return 2.7
        case 77..<80: return 2.3
        case 73..<77: return 2.0
        case 70..<73: return 1.7
        case 67..<70: return 1.3
        case 63..<67: return 1.0
        case 60..<63: return 0.7
        default: return 0.0
        }
    }

    static func letter(forPercent percent: Double) -> String {
        switch percent {
        case 93...: return "A"
        case 90..<93: return "A-"
        case 87..<90: return "B+"
        case 83..<87: return "B"
        case 80..<83: return "B-"
        case 77..<80: return "C+"
        case 73..<77: return "C"
        case 70..<73: return "C-"
        case 67..<70: return "D+"
        case 63..<67: return "D"
        case 60..<63: return "D-"
        default: return "F"
        }
    }

    static func unweightedGPA(_ courses: [CourseGrade]) -> Double? {
        let graded = courses.filter { $0.percent != nil }
        guard !graded.isEmpty else { return nil }
        let points = graded.reduce(0.0) { accumulated, course in
            accumulated + gpaPoints(forPercent: course.percent ?? 0)
        }
        return points / Double(graded.count)
    }

    static func weightedGPA(_ courses: [CourseGrade]) -> Double? {
        let graded = courses.filter { $0.percent != nil }
        guard !graded.isEmpty else { return nil }
        let points = graded.reduce(0.0) { accumulated, course in
            accumulated + gpaPoints(forPercent: course.percent ?? 0) + max(0, min(1.5, course.weightBonus))
        }
        return points / Double(graded.count)
    }
}
