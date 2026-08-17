import SwiftUI
import SwiftData

struct EventEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Commitment.name) private var commitments: [Commitment]
    @FocusState private var titleFocused: Bool

    var existing: EventItem?
    var defaultDate: Date?
    var defaultCommitment: Commitment?
    let palette: Palette

    @State private var title = ""
    @State private var startDate = Date()
    @State private var endDate = Date().addingTimeInterval(3600)
    @State private var isAllDay = false
    @State private var location = ""
    @State private var notes = ""
    @State private var colorHex = "4F8A82"
    @State private var commitmentID: PersistentIdentifier?
    @State private var remindMe = true
    @State private var leadMinutes = 30
    @State private var isAssessment = false
    @State private var suppressColorSync = false

    private let leadChoices: [Int] = [0, 5, 10, 15, 30, 60, 120, 1440]

    private var isEditing: Bool { existing != nil }
    private var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "Edit event" : "New event")
                    .font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("What") {
                    MacTextField(placeholder: "Title", text: $title, focusOnAppear: true, bordered: true)
                    MacTextField(placeholder: "Where (optional)", text: $location, bordered: true)
                }
                Section("When") {
                    Toggle("All day", isOn: $isAllDay)
                    DatePicker("Starts", selection: $startDate,
                               displayedComponents: isAllDay ? .date : [.date, .hourAndMinute])
                    if !isAllDay {
                        DatePicker("Ends", selection: $endDate, in: startDate..., displayedComponents: .hourAndMinute)
                    }
                }
                Section {
                    Toggle("This is a test or quiz", isOn: $isAssessment)
                } footer: {
                    Text("Meeter warns you when two or more land on the same day.")
                }
                Section("Remind me") {
                    Toggle("Send a heads-up", isOn: $remindMe)
                    if remindMe {
                        Picker("When", selection: $leadMinutes) {
                            ForEach(leadChoices, id: \.self) { minutes in
                                Text(leadLabel(minutes)).tag(minutes)
                            }
                        }
                    }
                }
                Section("Link a class (optional)") {
                    Picker("Class", selection: $commitmentID) {
                        Text("None").tag(PersistentIdentifier?.none)
                        ForEach(commitments) { commitment in
                            Text(commitment.name).tag(Optional(commitment.persistentModelID))
                        }
                    }
                }
                Section("Color") {
                    swatchRow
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
        .frame(width: 440, height: 620)
        .onAppear {
            populate()
            titleFocused = true
        }
        .onChange(of: startDate) { _, newValue in
            if endDate <= newValue {
                endDate = newValue.addingTimeInterval(3600)
            }
        }
        .onChange(of: commitmentID) { _, newValue in
            if suppressColorSync { suppressColorSync = false; return }
            if let commitment = commitments.first(where: { $0.persistentModelID == newValue }) {
                colorHex = commitment.colorHex
            }
        }
    }

    private var swatchRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(SubjectPalette.swatches) { swatch in
                    Button { colorHex = swatch.hex } label: {
                        Circle()
                            .fill(Color(hex: swatch.hex))
                            .frame(width: 28, height: 28)
                            .overlay(
                                Circle().strokeBorder(palette.textPrimary, lineWidth: colorHex == swatch.hex ? 2 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(swatch.name) color")
                    .accessibilityAddTraits(colorHex == swatch.hex ? [.isSelected] : [])
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func leadLabel(_ minutes: Int) -> String {
        switch minutes {
        case 0: return "At start time"
        case 1440: return "1 day before"
        case let m where m % 60 == 0: return "\(m / 60) hour\(m / 60 == 1 ? "" : "s") before"
        default: return "\(minutes) min before"
        }
    }

    private func populate() {
        if let existing {
            title = existing.title
            startDate = existing.date
            endDate = existing.endDate ?? existing.date.addingTimeInterval(3600)
            isAllDay = existing.isAllDay
            location = existing.location
            notes = existing.notes
            colorHex = existing.colorHex
            if existing.commitment != nil { suppressColorSync = true }
            commitmentID = existing.commitment?.persistentModelID
            remindMe = existing.remindMe
            leadMinutes = existing.leadMinutes
            isAssessment = existing.isAssessment
        } else {
            if let defaultDate {
                startDate = defaultDate
                endDate = defaultDate.addingTimeInterval(3600)
            }
            if let defaultCommitment {
                commitmentID = defaultCommitment.persistentModelID
                colorHex = defaultCommitment.colorHex
            }
        }
    }

    private func resolvedCommitment() -> Commitment? {
        guard let commitmentID else { return nil }
        return commitments.first { $0.persistentModelID == commitmentID }
    }

    private func save() {
        let target = existing ?? EventItem(title: "")
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.date = startDate
        target.endDate = isAllDay ? nil : endDate
        target.isAllDay = isAllDay
        target.location = location.trimmingCharacters(in: .whitespaces)
        target.notes = notes
        target.colorHex = colorHex
        target.commitment = resolvedCommitment()
        target.remindMe = remindMe
        target.leadMinutes = leadMinutes
        target.isAssessment = isAssessment
        if existing == nil {
            context.insert(target)
        }
        Task {
            if remindMe { await NotificationScheduler.shared.requestAuthorizationIfNeeded() }
            await NotificationScheduler.shared.refresh(context: context)
        }
        dismiss()
    }

    private func deleteItem() {
        if let existing {
            context.delete(existing)
        }
        Task { await NotificationScheduler.shared.refresh(context: context) }
        dismiss()
    }
}
