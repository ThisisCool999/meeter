import SwiftUI
import SwiftData

struct ServiceLogView: View {
    @Environment(\.palette) private var palette
    @Environment(AppActions.self) private var actions
    @Query(sort: \ServiceEntry.date, order: .reverse) private var entries: [ServiceEntry]

    private var totalHours: Double { entries.reduce(0) { $0 + $1.hours } }
    private var thisYearHours: Double {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: .now)
        return entries.filter { calendar.component(.year, from: $0.date) == year }.reduce(0) { $0 + $1.hours }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                HStack(spacing: 12) {
                    StatBubble(title: "Total hours", value: String(format: "%g", totalHours), palette: palette)
                    StatBubble(title: "This year", value: String(format: "%g", thisYearHours), palette: palette)
                    StatBubble(title: "Entries", value: "\(entries.count)", palette: palette)
                }
                entriesSection
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Service hours")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                Text("Log volunteering and activities — keep a running total for graduation or applications.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Button { actions.route = .newServiceEntry } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundStyle(palette.primary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Log service hours")
        }
    }

    private var entriesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if entries.isEmpty {
                CozyCard(palette: palette) {
                    Text("Nothing logged yet. Tap + to add your first hours.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(entries) { entry in
                    Button { actions.route = .editServiceEntry(entry) } label: {
                        entryRow(entry)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Opens service entry")
                }
            }
        }
    }

    private func entryRow(_ entry: ServiceEntry) -> some View {
        CozyCard(palette: palette) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.activity)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    HStack(spacing: 6) {
                        Text(entry.date, format: .dateTime.month().day().year())
                        if !entry.organization.isEmpty {
                            Text("· \(entry.organization)")
                        }
                        Text("· \(entry.category)")
                    }
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Text(String(format: "%g h", entry.hours))
                    .font(.system(.headline, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.primary)
            }
        }
    }
}

struct ServiceEntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Commitment.name) private var commitments: [Commitment]
    @FocusState private var activityFocused: Bool

    var existing: ServiceEntry?
    let palette: Palette

    @State private var activity = ""
    @State private var organization = ""
    @State private var date = Date()
    @State private var hours = 1.0
    @State private var category = "Community"
    @State private var notes = ""
    @State private var commitmentID: PersistentIdentifier?

    private let categories = ["Community", "School", "Religious", "Environmental", "Tutoring", "Arts", "Sports", "Other"]
    private var isEditing: Bool { existing != nil }
    private var canSave: Bool { !activity.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "Edit service entry" : "Log service hours")
                    .font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("What you did") {
                    MacTextField(placeholder: "Activity", text: $activity, focusOnAppear: true, bordered: true)
                    MacTextField(placeholder: "Organization (optional)", text: $organization, bordered: true)
                    Picker("Category", selection: $category) {
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }
                }
                Section("When & how long") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    Stepper("Hours: \(hours, specifier: "%g")", value: $hours, in: 0.5...24, step: 0.5)
                }
                Section("Link a class (optional)") {
                    Picker("Class", selection: $commitmentID) {
                        Text("None").tag(PersistentIdentifier?.none)
                        ForEach(commitments) { commitment in
                            Text(commitment.name).tag(Optional(commitment.persistentModelID))
                        }
                    }
                }
                Section("Notes") {
                    MacTextEditor(placeholder: "Anything to remember", text: $notes)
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
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 440, height: 560)
        .onAppear {
            populate()
            activityFocused = true
        }
    }

    private func populate() {
        guard let existing else { return }
        activity = existing.activity
        organization = existing.organization
        date = existing.date
        hours = existing.hours
        category = existing.category
        notes = existing.notes
        commitmentID = existing.commitment?.persistentModelID
    }

    private func save() {
        let target = existing ?? ServiceEntry(activity: "")
        target.activity = activity.trimmingCharacters(in: .whitespaces)
        target.organization = organization.trimmingCharacters(in: .whitespaces)
        target.date = date
        target.hours = hours
        target.category = category
        target.notes = notes
        target.commitment = commitments.first { $0.persistentModelID == commitmentID }
        if existing == nil {
            context.insert(target)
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
