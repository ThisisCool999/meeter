import SwiftUI
import SwiftData

private struct SlotDraft: Identifiable {
    let id = UUID()
    var dayIndex: Int
    var start: Date
    var end: Date
}

struct CommitmentEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var configs: [ScheduleConfig]

    var existing: Commitment?
    let palette: Palette

    @State private var name = ""
    @State private var kind: CommitmentKind = .course
    @State private var level: CourseLevel?
    @State private var teacher = ""
    @State private var teacherEmail = ""
    @State private var extraHelp = ""
    @State private var room = ""
    @State private var colorHex = SubjectPalette.defaultHex
    @State private var symbolName = "book.closed"
    @State private var slots: [SlotDraft] = []

    private var config: ScheduleConfig? { configs.first }
    private var isWeekly: Bool { (config?.system ?? .weekly) == .weekly }
    private var isEditing: Bool { existing != nil }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    private var dayOptions: [(value: Int, label: String)] {
        if isWeekly {
            let symbols = Calendar.current.weekdaySymbols
            return (1...7).map { (value: $0, label: symbols[$0 - 1]) }
        } else {
            let names = config?.dayTypeNames ?? ["A", "B"]
            return names.indices.map { (value: $0, label: names[$0]) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(isEditing ? "Edit subject" : "New subject")
                    .font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("Basics") {
                    MacTextField(placeholder: "Name", text: $name, bordered: true)
                    Picker("Type", selection: $kind) {
                        ForEach(CommitmentKind.allCases) { Text($0.displayName).tag($0) }
                    }
                    MacTextField(placeholder: "Room", text: $room, bordered: true)
                }
                if kind == .course {
                    Section {
                        Picker("Level", selection: $level) {
                            Text("Regular").tag(CourseLevel?.none)
                            ForEach(CourseLevel.allCases) { courseLevel in
                                Text(courseLevel.displayName).tag(Optional(courseLevel))
                            }
                        }
                    } header: {
                        Text("For your GPA")
                    } footer: {
                        Text("Your weighted GPA gives harder classes a bonus: Honors +0.5, AP/IB/Dual +1.0. Unweighted GPA treats every class the same. Either way, every class counts equally.")
                    }
                }
                Section("Teacher & extra help") {
                    MacTextField(placeholder: "Teacher", text: $teacher, bordered: true)
                    MacTextField(placeholder: "Teacher email", text: $teacherEmail, bordered: true)
                    MacTextEditor(placeholder: "Extra-help hours (e.g. Tue/Thu lunch, rm 204)", text: $extraHelp)
                }
                Section("Color") { swatches }
                Section("Icon") { symbols }
                Section("Meets") {
                    ForEach($slots) { $slot in
                        slotRow(slot: $slot)
                    }
                    Button(action: addSlot) {
                        Label("Add a meeting time", systemImage: "plus")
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
        .frame(width: 460, height: 660)
        .onAppear(perform: populate)
    }

    private var swatches: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(SubjectPalette.swatches) { swatch in
                    Button { colorHex = swatch.hex } label: {
                        Circle()
                            .fill(Color(hex: swatch.hex))
                            .frame(width: 26, height: 26)
                            .overlay(
                                Circle().strokeBorder(palette.textPrimary, lineWidth: colorHex == swatch.hex ? 2 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(swatch.name) color")
                    .accessibilityAddTraits(colorHex == swatch.hex ? [.isSelected] : [])
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var symbols: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                ForEach(SubjectPalette.symbols, id: \.self) { symbol in
                    Button { symbolName = symbol } label: {
                        Image(systemName: symbol)
                            .font(.title3)
                            .foregroundStyle(symbolName == symbol ? palette.primary : palette.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(symbol.replacingOccurrences(of: ".", with: " ")) icon")
                    .accessibilityAddTraits(symbolName == symbol ? [.isSelected] : [])
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func slotRow(slot: Binding<SlotDraft>) -> some View {
        HStack {
            Picker("", selection: slot.dayIndex) {
                ForEach(dayOptions, id: \.value) { option in
                    Text(option.label).tag(option.value)
                }
            }
            .labelsHidden()
            .accessibilityLabel("Day")
            DatePicker("", selection: slot.start, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .accessibilityLabel("Start time")
            Text("to").foregroundStyle(palette.textSecondary)
            DatePicker("", selection: slot.end, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .accessibilityLabel("End time")
            Button {
                let removed = slot.wrappedValue.id
                slots.removeAll { $0.id == removed }
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.plain)
            .foregroundStyle(palette.danger)
            .accessibilityLabel("Remove meeting time")
        }
    }

    private func addSlot() {
        let defaultDay = dayOptions.first?.value ?? 0
        slots.append(SlotDraft(dayIndex: defaultDay,
                               start: time(8, 0),
                               end: time(9, 0)))
    }

    private func time(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(from: DateComponents(hour: hour, minute: minute)) ?? Date()
    }

    private func minutes(_ date: Date) -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    private func populate() {
        guard let existing else {
            if slots.isEmpty { addSlot() }
            return
        }
        name = existing.name
        kind = existing.kind
        level = existing.level
        teacher = existing.teacher
        teacherEmail = existing.teacherEmail
        extraHelp = existing.extraHelp
        room = existing.room
        colorHex = existing.colorHex
        symbolName = existing.symbolName
        slots = existing.slots.map { slot in
            let dayIndex = isWeekly ? (slot.weekday ?? (dayOptions.first?.value ?? 0)) : (slot.dayTypeIndex ?? 0)
            return SlotDraft(dayIndex: dayIndex,
                             start: time(slot.startMinutes / 60, slot.startMinutes % 60),
                             end: time(slot.endMinutes / 60, slot.endMinutes % 60))
        }
    }

    private func save() {
        let target = existing ?? Commitment(name: "")
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.kind = kind
        target.level = level
        target.teacher = teacher
        target.teacherEmail = teacherEmail.trimmingCharacters(in: .whitespaces)
        target.extraHelp = extraHelp
        target.room = room
        target.colorHex = colorHex
        target.symbolName = symbolName
        if existing == nil {
            context.insert(target)
        }
        for old in target.slots {
            context.delete(old)
        }
        for draft in slots {
            let slot = MeetingSlot(weekday: isWeekly ? draft.dayIndex : nil,
                                   dayTypeIndex: isWeekly ? nil : draft.dayIndex,
                                   startMinutes: minutes(draft.start),
                                   endMinutes: minutes(draft.end),
                                   commitment: target)
            context.insert(slot)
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
