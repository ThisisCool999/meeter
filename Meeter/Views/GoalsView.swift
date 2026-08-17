import SwiftUI
import SwiftData

struct GoalsView: View {
    @Environment(\.palette) private var palette
    @Environment(AppActions.self) private var actions
    @Query(sort: \Goal.createdAt) private var goals: [Goal]
    @Query(sort: \Commitment.name) private var commitments: [Commitment]
    @Query private var allCategories: [GradeCategory]

    private var courses: [Commitment] { commitments.filter { $0.kind == .course } }
    private var activeGoals: [Goal] {
        goals.filter { !$0.isDone }
            .sorted { $0.importance.sortRank != $1.importance.sortRank ? $0.importance.sortRank < $1.importance.sortRank : $0.createdAt < $1.createdAt }
    }
    private var doneGoals: [Goal] { goals.filter { $0.isDone } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if goals.isEmpty {
                    CozyCard(palette: palette) {
                        Text("No goals yet. Add what you're working toward — a grade, a habit, making a team — and track it here.")
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                } else {
                    ForEach(activeGoals) { goal in goalCard(goal) }
                    if !doneGoals.isEmpty {
                        Text("Done")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                            .padding(.top, 6)
                        ForEach(doneGoals) { goal in goalCard(goal) }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Goals")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                Text("What you're working toward.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Button { actions.route = .newGoal } label: { Label("New", systemImage: "plus") }
                .buttonStyle(.borderedProminent)
                .tint(palette.primary)
        }
    }

    private func goalCard(_ goal: Goal) -> some View {
        let fraction = GoalAdapter.progress(for: goal, courses: courses, allCategories: allCategories)
        return CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Button { goal.isDone.toggle() } label: {
                        Image(systemName: goal.isDone ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(goal.isDone ? palette.success : Color(hex: goal.colorHex))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(goal.isDone ? "Mark goal not done" : "Mark goal done")
                    Button { actions.route = .editGoal(goal) } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(goal.title)
                                    .font(.system(.headline, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                    .strikethrough(goal.isDone)
                                if goal.importance != .medium {
                                    importanceTag(goal.importance)
                                }
                                Text(goalSubtitle(goal))
                                    .font(.system(.subheadline, design: .rounded))
                                    .foregroundStyle(palette.textSecondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                            if let target = goal.targetDate {
                                Text(target, format: .dateTime.month().day())
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if !goal.isDone, let fraction {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: fraction)
                            .tint(Color(hex: goal.colorHex))
                        Text(progressLabel(goal, fraction: fraction))
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Progress: \(progressLabel(goal, fraction: fraction))")
                }
            }
        }
    }

    private func goalSubtitle(_ goal: Goal) -> String {
        if !goal.detail.isEmpty { return goal.detail }
        switch goal.kind {
        case .courseGrade: return goal.linkedCommitment.map { "Grade goal · \($0.name)" } ?? "Course grade goal"
        case .gpa: return "GPA goal"
        case .honorRoll: return "Honor roll"
        case .custom: return "Personal goal"
        }
    }

    private func progressLabel(_ goal: Goal, fraction: Double) -> String {
        let pct = Int((fraction * 100).rounded())
        let current = GoalAdapter.currentValue(for: goal, courses: courses, allCategories: allCategories)
        let target = GoalAdapter.target(for: goal)
        switch goal.kind {
        case .courseGrade:
            if let current, let target {
                return "\(pct)% there · now \(Int(current.rounded()))% → target \(Int(target.rounded()))%"
            }
        case .gpa, .honorRoll:
            if let current, let target {
                return "\(pct)% there · GPA \(String(format: "%.2f", current)) → \(String(format: "%.2f", target))"
            }
        case .custom:
            break
        }
        return "\(pct)% there"
    }

    private func importanceTag(_ importance: GoalImportance) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "flag.fill")
                .font(.system(.caption2, design: .rounded))
            Text(importance.displayName)
                .font(.system(.caption2, design: .rounded).weight(.semibold))
        }
        .foregroundStyle(importanceColor(importance))
        .accessibilityLabel("Importance: \(importance.displayName)")
    }

    private func importanceColor(_ importance: GoalImportance) -> Color {
        switch importance {
        case .high: return palette.danger
        case .medium: return palette.warning
        case .low: return palette.textSecondary
        }
    }
}

struct GoalEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Commitment.name) private var commitments: [Commitment]
    @FocusState private var titleFocused: Bool

    var existing: Goal?
    let palette: Palette

    @State private var title = ""
    @State private var detail = ""
    @State private var kind: GoalKind = .custom
    @State private var importance: GoalImportance = .medium
    @State private var targetText = ""
    @State private var linkedCourseID: PersistentIdentifier?
    @State private var hasTarget = false
    @State private var targetDate = Date()

    private var courses: [Commitment] { commitments.filter { $0.kind == .course } }
    private var isEditing: Bool { existing != nil }
    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "Edit goal" : "New goal")
                    .font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("Goal") {
                    MacTextField(placeholder: "e.g. Get a B+ in Chemistry", text: $title, focusOnAppear: true, bordered: true)
                    MacTextEditor(placeholder: "Notes", text: $detail)
                }
                Section("Type") {
                    Picker("Kind", selection: $kind) {
                        ForEach(GoalKind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                    Picker("Importance", selection: $importance) {
                        ForEach(GoalImportance.allCases) { level in
                            Text(level.displayName).tag(level)
                        }
                    }
                    if kind.needsCourse {
                        Picker("Class", selection: $linkedCourseID) {
                            Text("Choose…").tag(Optional<PersistentIdentifier>.none)
                            ForEach(courses) { course in
                                Text(course.name).tag(Optional(course.persistentModelID))
                            }
                        }
                    }
                    if kind.needsTarget {
                        MacTextField(placeholder: kind == .gpa ? "Target GPA (e.g. 3.7)" : "Target grade % (e.g. 90)", text: $targetText, bordered: true)
                    }
                    if kind == .honorRoll {
                        Text("Tracks your weighted GPA toward \(String(format: "%.1f", GoalAdapter.honorRollGPA)).")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Target date") {
                    Toggle("Set a target date", isOn: $hasTarget)
                    if hasTarget {
                        DatePicker("By", selection: $targetDate, displayedComponents: .date)
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                if isEditing {
                    Button(role: .destructive, action: deleteItem) { Text("Delete") }
                }
                Spacer()
                Button("Cancel", action: dismiss.callAsFunction)
                Button(isEditing ? "Save" : "Add", action: save)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(!canSave)
            }
            .padding()
        }
        .frame(width: 440, height: 560)
        .onAppear {
            populate()
            titleFocused = true
        }
    }

    private func populate() {
        guard let existing else { return }
        title = existing.title
        detail = existing.detail
        kind = existing.kind
        importance = existing.importance
        linkedCourseID = existing.linkedCommitment?.persistentModelID
        if let target = existing.targetValue {
            targetText = existing.kind == .gpa ? String(format: "%.2f", target) : String(Int(target.rounded()))
        }
        hasTarget = existing.targetDate != nil
        targetDate = existing.targetDate ?? Date()
    }

    private func save() {
        let goal = existing ?? Goal(title: "")
        goal.title = title.trimmingCharacters(in: .whitespaces)
        goal.detail = detail
        goal.kind = kind
        goal.importance = importance
        goal.linkedCommitment = kind.needsCourse ? courses.first { $0.persistentModelID == linkedCourseID } : nil
        if kind.needsTarget {
            let cleaned = targetText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "%", with: "")
            goal.targetValue = Double(cleaned)
        } else {
            goal.targetValue = nil
        }
        goal.targetDate = hasTarget ? targetDate : nil
        if existing == nil {
            context.insert(goal)
        }
        dismiss()
    }

    private func deleteItem() {
        if let existing {
            context.delete(existing)
        }
        dismiss()
    }
}
