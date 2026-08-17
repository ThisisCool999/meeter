import SwiftUI
import SwiftData

struct ReminderEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var commitments: [Commitment]
    @Query private var allCategories: [GradeCategory]
    @Query private var settingsList: [AppSettings]
    @Query private var configs: [ScheduleConfig]
    @FocusState private var titleFocused: Bool

    var existing: ReminderItem?
    var defaultDueDate: Date?
    var defaultCommitment: Commitment?
    let palette: Palette

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = true
    @State private var dueDate = Date()
    @State private var commitmentID: PersistentIdentifier?
    @State private var leadHours = 12
    @State private var gradeCategoryID: PersistentIdentifier?
    @State private var points = 100.0
    @State private var repeatKind: RecurrenceKind = .none
    @State private var repeatWeekday = 2
    @State private var repeatDayTypeIndex = 0

    private var config: ScheduleConfig? { configs.first }
    private var dayTypeNames: [String] { config?.dayTypeNames ?? [] }
    private var rotationSchedule: Bool { (config?.system ?? .weekly) != .weekly && !dayTypeNames.isEmpty }
    private var repeatKinds: [RecurrenceKind] {
        var kinds: [RecurrenceKind] = [.none, .daily, .weekly, .schoolDays]
        if rotationSchedule { kinds.append(.dayType) }
        return kinds
    }

    private var isEditing: Bool { existing != nil }
    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }
    private var classCategories: [GradeCategory] {
        allCategories.filter { $0.commitment?.persistentModelID == commitmentID }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "Edit reminder" : "New reminder")
                    .font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("What") {
                    MacTextField(placeholder: "Title", text: $title, focusOnAppear: true, bordered: true)
                    MacTextEditor(placeholder: "Notes", text: $notes)
                }
                Section("When") {
                    Toggle("Has a due date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("Due", selection: $dueDate)
                        Stepper("Remind \(leadHours)h before", value: $leadHours, in: 0...72)
                    }
                }
                if !isEditing {
                    Section("Repeat") {
                        Picker("Repeats", selection: $repeatKind) {
                            ForEach(repeatKinds) { kind in
                                Text(kind.displayName).tag(kind)
                            }
                        }
                        if repeatKind == .weekly {
                            Picker("On", selection: $repeatWeekday) {
                                ForEach(1...7, id: \.self) { wd in
                                    Text(weekdayName(wd)).tag(wd)
                                }
                            }
                        }
                        if repeatKind == .dayType {
                            Picker("Day type", selection: $repeatDayTypeIndex) {
                                ForEach(Array(dayTypeNames.enumerated()), id: \.offset) { index, name in
                                    Text("\(name) day").tag(index)
                                }
                            }
                        }
                        if repeatKind != .none {
                            Text("Meeter will keep this on your list automatically — it repeats \(repeatSummary) at \(TimeOfDay.label(minutes: dueMinutes)). Turn it off in To-Do ▸ Repeating.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Class") {
                    Picker("Linked class", selection: $commitmentID) {
                        Text("None").tag(PersistentIdentifier?.none)
                        ForEach(commitments) { commitment in
                            Text(commitment.name).tag(Optional(commitment.persistentModelID))
                        }
                    }
                }
                if commitmentID != nil && !classCategories.isEmpty {
                    Section("Counts toward grade (optional)") {
                        Picker("Category", selection: $gradeCategoryID) {
                            Text("Not graded").tag(PersistentIdentifier?.none)
                            ForEach(classCategories) { category in
                                Text(category.name).tag(Optional(category.persistentModelID))
                            }
                        }
                        if gradeCategoryID != nil {
                            HStack {
                                Text("Worth")
                                Spacer()
                                MacNumberField(placeholder: "Points", value: $points)
                                Text("pts").foregroundStyle(.secondary)
                            }
                        }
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
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 420, height: 540)
        .onAppear {
            populate()
            titleFocused = true
        }
        .onChange(of: commitmentID) { _, newValue in
            if let gid = gradeCategoryID,
               let category = allCategories.first(where: { $0.persistentModelID == gid }),
               category.commitment?.persistentModelID != newValue {
                gradeCategoryID = nil
            }
        }
    }

    private func populate() {
        if let existing {
            title = existing.title
            notes = existing.notes
            hasDueDate = existing.dueDate != nil
            dueDate = existing.dueDate ?? Date()
            commitmentID = existing.commitment?.persistentModelID
            leadHours = (existing.leadOffsetsMinutes.first ?? 720) / 60
            gradeCategoryID = existing.gradeCategory?.persistentModelID
            points = existing.pointsPossible ?? 100
        } else {
            if let defaultDueDate {
                dueDate = defaultDueDate
                hasDueDate = true
            }
            if let defaultCommitment {
                commitmentID = defaultCommitment.persistentModelID
            }
        }
    }

    private func resolvedCommitment() -> Commitment? {
        guard let commitmentID else { return nil }
        return commitments.first { $0.persistentModelID == commitmentID }
    }

    private func weekdayName(_ weekday: Int) -> String {
        let symbols = Calendar.current.weekdaySymbols
        let idx = weekday - 1
        return (idx >= 0 && idx < symbols.count) ? symbols[idx] : "Day"
    }

    private var dueMinutes: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: dueDate)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private var repeatSummary: String {
        switch repeatKind {
        case .none: return ""
        case .daily: return "every day"
        case .weekly: return "every \(weekdayName(repeatWeekday))"
        case .schoolDays: return "every school day"
        case .dayType:
            let name = (repeatDayTypeIndex >= 0 && repeatDayTypeIndex < dayTypeNames.count) ? dayTypeNames[repeatDayTypeIndex] : "rotation"
            return "every \(name) day"
        }
    }

    private func save() {
        if existing == nil && repeatKind != .none {
            saveRecurring()
            return
        }
        let target = existing ?? ReminderItem(title: "")
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.notes = notes
        target.dueDate = hasDueDate ? dueDate : nil
        target.leadOffsetsMinutes = [max(0, leadHours) * 60]
        target.commitment = resolvedCommitment()
        if let gradeCategoryID, let category = allCategories.first(where: { $0.persistentModelID == gradeCategoryID }) {
            target.gradeCategory = category
            target.pointsPossible = points
        } else {
            target.gradeCategory = nil
            target.pointsPossible = nil
        }
        if existing == nil {
            context.insert(target)
        }
        Task {
            await NotificationScheduler.shared.requestAuthorizationIfNeeded()
            await NotificationScheduler.shared.refresh(context: context)
        }
        dismiss()
    }

    private func saveRecurring() {
        let template = RecurringReminder(title: title.trimmingCharacters(in: .whitespaces),
                                         notes: notes,
                                         kind: repeatKind,
                                         weekday: repeatKind == .weekly ? repeatWeekday : nil,
                                         dayTypeIndex: repeatKind == .dayType ? repeatDayTypeIndex : nil,
                                         hour: dueMinutes / 60,
                                         minute: dueMinutes % 60,
                                         leadOffsetsMinutes: [max(0, leadHours) * 60],
                                         commitment: resolvedCommitment())
        context.insert(template)
        try? context.save()
        RecurringReminderPlanner.materialize(context: context)
        Task {
            await NotificationScheduler.shared.requestAuthorizationIfNeeded()
            await NotificationScheduler.shared.refresh(context: context)
        }
        dismiss()
    }

    private func deleteItem() {
        if let existing {
            let source = existing.sourceGroupReminderUUID
            if !source.isEmpty, let settings = settingsList.first,
               !settings.dismissedGroupReminderUUIDs.contains(source) {
                settings.dismissedGroupReminderUUIDs.append(source)
            }
            context.delete(existing)
        }
        Task { await NotificationScheduler.shared.refresh(context: context) }
        dismiss()
    }
}
