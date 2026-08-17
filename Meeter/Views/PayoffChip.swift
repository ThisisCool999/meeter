import SwiftUI
import SwiftData

struct PayoffChip: View {
    let reminder: ReminderItem
    let palette: Palette
    @Query private var allCategories: [GradeCategory]

    var body: some View {
        if let info = payoff {
            HStack(spacing: 4) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.caption2)
                Text(info)
                    .font(.system(.caption, design: .rounded).weight(.medium))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(palette.success.opacity(0.16))
            .foregroundStyle(palette.success)
            .clipShape(Capsule())
            .accessibilityElement(children: .combine)
        }
    }

    private var payoff: String? {
        guard let category = reminder.gradeCategory,
              let points = reminder.pointsPossible, points > 0,
              let commitment = category.commitment else { return nil }
        let categories = allCategories.filter { $0.commitment?.persistentModelID == commitment.persistentModelID }
        guard let now = GradeAdapter.projectedGrade(for: categories),
              let ace = GradeAdapter.projectedIfAdded(categories: categories,
                                                      categoryID: category.persistentModelID,
                                                      points: points,
                                                      fraction: 1.0)
        else { return nil }
        let nowRounded = Int(now.rounded())
        let aceRounded = Int(ace.rounded())
        if aceRounded <= nowRounded {
            return "\(commitment.name): holds your \(nowRounded)%"
        }
        var text = "\(commitment.name): \(nowRounded)% → \(aceRounded)% if you ace it"
        if let avgPct = GradeAdapter.average(for: category),
           let atPace = GradeAdapter.projectedIfAdded(categories: categories,
                                                      categoryID: category.persistentModelID,
                                                      points: points,
                                                      fraction: avgPct / 100) {
            let atPaceRounded = Int(atPace.rounded())
            if atPaceRounded != aceRounded {
                text += " · \(atPaceRounded)% at your average"
            }
        }
        return text
    }
}
