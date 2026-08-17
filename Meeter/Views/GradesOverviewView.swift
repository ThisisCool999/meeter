import SwiftUI
import SwiftData

struct GradesOverviewView: View {
    @Environment(\.palette) private var palette
    @Environment(AppActions.self) private var actions
    @Query(sort: \Commitment.name) private var commitments: [Commitment]
    @Query private var allCategories: [GradeCategory]

    private var courses: [Commitment] {
        commitments.filter { $0.kind == .course }
    }

    private func categories(for commitment: Commitment) -> [GradeCategory] {
        allCategories.filter { $0.commitment?.persistentModelID == commitment.persistentModelID }
    }

    private func percent(for commitment: Commitment) -> Double? {
        GradeAdapter.projectedGrade(for: categories(for: commitment))
    }

    private func bonus(for level: CourseLevel?) -> Double {
        level?.weightBonus ?? 0
    }

    private var courseGrades: [CourseGrade] {
        courses.map { CourseGrade(percent: percent(for: $0), weightBonus: bonus(for: $0.level)) }
    }

    private var weighted: Double? { GPAEngine.weightedGPA(courseGrades) }
    private var unweighted: Double? { GPAEngine.unweightedGPA(courseGrades) }
    private var gradedCount: Int { courses.filter { percent(for: $0) != nil }.count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                gpaCard
                coursesSection
                disclaimer
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Grades")
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .foregroundStyle(palette.textPrimary)
            Text("Your projected GPA across every class, updated as you add grades.")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
    }

    private var gpaCard: some View {
        HStack(spacing: 12) {
            StatBubble(title: "Weighted GPA", value: weighted.map { String(format: "%.2f", $0) } ?? "—", palette: palette)
            StatBubble(title: "Unweighted GPA", value: unweighted.map { String(format: "%.2f", $0) } ?? "—", palette: palette)
            StatBubble(title: "Graded classes", value: "\(gradedCount)/\(courses.count)", palette: palette)
        }
    }

    private var coursesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Classes")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            if courses.isEmpty {
                CozyCard(palette: palette) {
                    Text("Add your classes (and their grades) and your GPA shows up here.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(courses) { course in
                    Button { actions.route = .editCommitment(course) } label: {
                        courseRow(course)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Edit level")
                }
            }
        }
    }

    private func courseRow(_ course: Commitment) -> some View {
        let pct = percent(for: course)
        return CozyCard(palette: palette) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(hex: course.colorHex))
                    .frame(width: 6, height: 40)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(course.name)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    if let level = course.level, level != .regular {
                        Text(level.displayName)
                            .font(.system(.caption, design: .rounded).weight(.medium))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(palette.secondary.opacity(0.18))
                            .clipShape(Capsule())
                            .foregroundStyle(palette.textPrimary)
                    }
                }
                Spacer()
                if let pct {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(Int(pct.rounded()))% · \(GPAEngine.letter(forPercent: pct))")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text(String(format: "%.1f pts", GPAEngine.gpaPoints(forPercent: pct) + bonus(for: course.level)))
                            .font(.system(.caption, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.textSecondary)
                    }
                } else {
                    Text("No grades yet")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }

    private var disclaimer: some View {
        Text("GPA is an estimate from your current grades. Weighting (Honors +0.5, AP/IB/Dual +1.0) is a common convention — your school's scale may differ. Classes without grades aren't counted.")
            .font(.footnote)
            .foregroundStyle(palette.textSecondary)
    }
}
