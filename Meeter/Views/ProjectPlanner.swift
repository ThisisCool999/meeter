import SwiftUI
import SwiftData

struct ProjectStep {
    let name: String
    let fraction: Double
}

struct ProjectTemplate: Identifiable {
    let id: String
    let name: String
    let icon: String
    let steps: [ProjectStep]
}

enum ProjectTemplates {
    static let all: [ProjectTemplate] = [
        ProjectTemplate(id: "essay", name: "Essay / paper", icon: "doc.text", steps: [
            ProjectStep(name: "Pick a topic & thesis", fraction: 0.1),
            ProjectStep(name: "Research & gather sources", fraction: 0.3),
            ProjectStep(name: "Write an outline", fraction: 0.45),
            ProjectStep(name: "Write the first draft", fraction: 0.7),
            ProjectStep(name: "Revise & edit", fraction: 0.9),
            ProjectStep(name: "Proofread & submit", fraction: 1.0)
        ]),
        ProjectTemplate(id: "presentation", name: "Presentation", icon: "person.bubble", steps: [
            ProjectStep(name: "Choose topic & key points", fraction: 0.15),
            ProjectStep(name: "Research content", fraction: 0.4),
            ProjectStep(name: "Build the slides", fraction: 0.65),
            ProjectStep(name: "Write speaker notes", fraction: 0.8),
            ProjectStep(name: "Practice out loud", fraction: 0.95),
            ProjectStep(name: "Present", fraction: 1.0)
        ]),
        ProjectTemplate(id: "test", name: "Study for a test", icon: "graduationcap", steps: [
            ProjectStep(name: "Gather notes & review guide", fraction: 0.2),
            ProjectStep(name: "Make flashcards / summary", fraction: 0.45),
            ProjectStep(name: "Practice problems", fraction: 0.7),
            ProjectStep(name: "Review weak spots", fraction: 0.9),
            ProjectStep(name: "Final review & rest", fraction: 1.0)
        ]),
        ProjectTemplate(id: "lab", name: "Lab report", icon: "flask", steps: [
            ProjectStep(name: "Write purpose & hypothesis", fraction: 0.15),
            ProjectStep(name: "Record data & observations", fraction: 0.4),
            ProjectStep(name: "Analysis & calculations", fraction: 0.65),
            ProjectStep(name: "Write conclusion", fraction: 0.85),
            ProjectStep(name: "Format & submit", fraction: 1.0)
        ]),
        ProjectTemplate(id: "reading", name: "Big reading / book", icon: "book", steps: [
            ProjectStep(name: "Read first third", fraction: 0.33),
            ProjectStep(name: "Read second third", fraction: 0.66),
            ProjectStep(name: "Finish the reading", fraction: 0.9),
            ProjectStep(name: "Notes & response", fraction: 1.0)
        ])
    ]
}

struct ProjectPlannerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Commitment.name) private var commitments: [Commitment]
    @FocusState private var nameFocused: Bool

    var defaultCommitment: Commitment?
    let palette: Palette

    @State private var projectName = ""
    @State private var dueDate = Date().addingTimeInterval(14 * 24 * 3600)
    @State private var templateID = "essay"
    @State private var commitmentID: PersistentIdentifier?

    private var template: ProjectTemplate {
        ProjectTemplates.all.first { $0.id == templateID } ?? ProjectTemplates.all[0]
    }
    private var canSave: Bool { !projectName.trimmingCharacters(in: .whitespaces).isEmpty }

    private var plannedSteps: [(name: String, due: Date)] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        let due = calendar.startOfDay(for: dueDate)
        let total = due.timeIntervalSince(start)
        guard total > 0 else {
            return template.steps.map { ($0.name, due) }
        }
        return template.steps.map { step in
            (step.name, start.addingTimeInterval(total * step.fraction))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Plan a project")
                    .font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("Project") {
                    MacTextField(placeholder: "Name (e.g. History research paper)", text: $projectName, focusOnAppear: true, bordered: true)
                    DatePicker("Final due date", selection: $dueDate, displayedComponents: .date)
                }
                Section("Class (optional)") {
                    Picker("Class", selection: $commitmentID) {
                        Text("None").tag(PersistentIdentifier?.none)
                        ForEach(commitments) { commitment in
                            Text(commitment.name).tag(Optional(commitment.persistentModelID))
                        }
                    }
                }
                Section("Template") {
                    Picker("Break it down like", selection: $templateID) {
                        ForEach(ProjectTemplates.all) { option in
                            Label(option.name, systemImage: option.icon).tag(option.id)
                        }
                    }
                    .pickerStyle(.inline)
                }
                Section("Meeter will add these reminders") {
                    ForEach(Array(plannedSteps.enumerated()), id: \.offset) { _, step in
                        HStack {
                            Image(systemName: "checklist")
                                .foregroundStyle(palette.primary)
                                .accessibilityHidden(true)
                            Text(step.name)
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text(step.due, format: .dateTime.month().day())
                                .font(.system(.caption, design: .rounded).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Cancel", action: dismiss.callAsFunction)
                Button("Add \(plannedSteps.count) reminders", action: create)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(!canSave)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 470, height: 620)
        .onAppear {
            if let defaultCommitment { commitmentID = defaultCommitment.persistentModelID }
            nameFocused = true
        }
    }

    private func create() {
        let name = projectName.trimmingCharacters(in: .whitespaces)
        let commitment = commitments.first { $0.persistentModelID == commitmentID }
        for step in plannedSteps {
            let reminder = ReminderItem(title: "\(name) — \(step.name)",
                                        dueDate: step.due,
                                        commitment: commitment)
            context.insert(reminder)
        }
        Task {
            await NotificationScheduler.shared.requestAuthorizationIfNeeded()
            await NotificationScheduler.shared.refresh(context: context)
        }
        dismiss()
    }
}
