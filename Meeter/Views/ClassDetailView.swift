import SwiftUI
import SwiftData

struct ClassDetailView: View {
    @Environment(\.palette) private var palette
    @Environment(\.modelContext) private var context
    @Environment(AppActions.self) private var actions
    @Query private var configs: [ScheduleConfig]
    @Query private var allReminders: [ReminderItem]
    @Query private var allCategories: [GradeCategory]
    @Query private var allEvents: [EventItem]
    @Query private var allMaterials: [MaterialItem]
    @Query private var allGroups: [MeetGroup]

    let commitment: Commitment

    @ScaledMetric(relativeTo: .title) private var gradeNumberSize: CGFloat = 30
    @State private var newMaterial = ""

    private var config: ScheduleConfig? { configs.first }

    private var tasks: [ReminderItem] {
        allReminders
            .filter { $0.commitment?.persistentModelID == commitment.persistentModelID }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    private var categories: [GradeCategory] {
        allCategories.filter { $0.commitment?.persistentModelID == commitment.persistentModelID }
    }

    private var projected: Double? { GradeAdapter.projectedGrade(for: categories) }

    private var sortedSlots: [MeetingSlot] {
        commitment.slots.sorted { $0.startMinutes < $1.startMinutes }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if !commitment.teacher.isEmpty || !commitment.teacherEmail.isEmpty || !commitment.extraHelp.isEmpty {
                    teacherSection
                }
                gradeSection
                meetsSection
                materialsSection
                eventsSection
                tasksSection
                groupSuggestion
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
    }

    private var subtitle: String {
        [commitment.teacher, commitment.room].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: commitment.symbolName)
                .font(.system(size: 40))
                .foregroundStyle(Color(hex: commitment.colorHex))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(commitment.name)
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            Spacer()
            Button { actions.route = .editCommitment(commitment) } label: {
                Label("Edit", systemImage: "pencil")
            }
            .buttonStyle(.bordered)
            .tint(palette.primary)
        }
    }

    private var gradeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Grade")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Menu {
                    Button("Add category") { actions.route = .newGradeCategory(commitment) }
                    Button("Add grade") { actions.route = .newGradeEntry(commitment) }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.primary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel("Add grade category or grade")
            }
            CozyCard(palette: palette) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Projected grade")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        Text(projected.map { "\(Int($0.rounded()))%" } ?? "—")
                            .font(.system(size: gradeNumberSize, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                    }
                    Spacer()
                    if let projected {
                        Text(GPAEngine.letter(forPercent: projected))
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                            .foregroundStyle(palette.primary)
                    }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(projected.map { "Projected grade \(Int($0.rounded())) percent, \(GPAEngine.letter(forPercent: $0))" } ?? "Projected grade not available yet")
            if categories.isEmpty {
                CozyCard(palette: palette) {
                    Text("Add categories (like Tests 40%, Homework 20%) and your scores, and your projected grade shows up here.")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(categories) { category in
                    CozyCard(palette: palette) {
                        HStack(spacing: 6) {
                            Text(category.name)
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                            Text("· \(Int(category.weight))%")
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                            Spacer()
                            Text(GradeAdapter.average(for: category).map { "\(Int($0.rounded()))%" } ?? "—")
                                .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                }
            }
        }
    }

    private func slotDayLabel(_ slot: MeetingSlot) -> String {
        if let weekday = slot.weekday {
            let symbols = Calendar.current.weekdaySymbols
            return (weekday >= 1 && weekday <= 7) ? symbols[weekday - 1] : "Day"
        }
        if let index = slot.dayTypeIndex {
            let names = config?.dayTypeNames ?? []
            return (index >= 0 && index < names.count) ? "\(names[index]) day" : "Day \(index + 1)"
        }
        return "—"
    }

    private var meetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("When it meets")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            if sortedSlots.isEmpty {
                CozyCard(palette: palette) {
                    Text("No meeting times yet. Tap Edit to add when this class meets.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(sortedSlots) { slot in
                    CozyCard(palette: palette) {
                        HStack {
                            Text(slotDayLabel(slot))
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text("\(TimeOfDay.label(minutes: slot.startMinutes)) – \(TimeOfDay.label(minutes: slot.endMinutes))")
                                .font(.system(.subheadline, design: .rounded).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                }
            }
        }
    }

    private var classGroup: MeetGroup? {
        allGroups.first { $0.commitment?.persistentModelID == commitment.persistentModelID }
    }

    @ViewBuilder
    private var groupSuggestion: some View {
        if let classGroup {
            CozyCard(palette: palette) {
                HStack(spacing: 12) {
                    Image(systemName: "person.3.fill")
                        .font(.title3)
                        .foregroundStyle(palette.primary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Class group")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text("\(classGroup.members.count) member\(classGroup.members.count == 1 ? "" : "s") · share schedules & meeting times")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer(minLength: 8)
                    Button("Open") { actions.pendingGroup = classGroup.persistentModelID }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                }
            }
        } else {
            CozyCard(palette: palette) {
                HStack(spacing: 12) {
                    Image(systemName: "person.3.fill")
                        .font(.title3)
                        .foregroundStyle(palette.primary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Coordinate with your class")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text("Make a group to share schedules, meeting times, and assignments with classmates.")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer(minLength: 8)
                    Button("Create group") { actions.route = .newGroup(commitment) }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                }
            }
        }
    }

    private var teacherSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Teacher & extra help")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            CozyCard(palette: palette) {
                VStack(alignment: .leading, spacing: 8) {
                    if !commitment.teacher.isEmpty {
                        Label(commitment.teacher, systemImage: "person.fill")
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                    }
                    if !commitment.teacherEmail.isEmpty, let url = URL(string: "mailto:\(commitment.teacherEmail)") {
                        Link(destination: url) {
                            Label(commitment.teacherEmail, systemImage: "envelope.fill")
                                .font(.system(.subheadline, design: .rounded))
                        }
                        .tint(palette.primary)
                    }
                    if !commitment.extraHelp.isEmpty {
                        Label(commitment.extraHelp, systemImage: "clock.fill")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
        }
    }

    private var materials: [MaterialItem] {
        allMaterials
            .filter { $0.commitment?.persistentModelID == commitment.persistentModelID }
            .sorted { $0.createdAt < $1.createdAt }
    }

    private var materialsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Materials")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            CozyCard(palette: palette) {
                VStack(alignment: .leading, spacing: 10) {
                    if materials.isEmpty {
                        Text("Add what you need for this class — textbook, calculator, lab goggles.")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    } else {
                        ForEach(materials) { item in
                            HStack(spacing: 10) {
                                Button { item.isObtained.toggle() } label: {
                                    Image(systemName: item.isObtained ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(item.isObtained ? palette.success : palette.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(item.isObtained ? "Mark not packed" : "Mark packed")
                                Text(item.name)
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                    .strikethrough(item.isObtained)
                                Spacer()
                                Button(role: .destructive) { context.delete(item) } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(palette.danger)
                                .accessibilityLabel("Delete \(item.name)")
                            }
                        }
                    }
                    HStack {
                        MacTextField(placeholder: "Add a material…", text: $newMaterial, bordered: true, onSubmit: addMaterial)
                        Button("Add", action: addMaterial)
                            .disabled(newMaterial.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        }
    }

    private func addMaterial() {
        let name = newMaterial.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        context.insert(MaterialItem(name: name, commitment: commitment))
        newMaterial = ""
    }

    private var classEvents: [EventItem] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return allEvents
            .filter { $0.commitment?.persistentModelID == commitment.persistentModelID }
            .filter { ($0.endDate ?? $0.date) >= today }
            .sorted { $0.date < $1.date }
    }

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Events")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button { actions.route = .newEventInClass(commitment) } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.primary)
                }
                .buttonStyle(.plain)
                .help("Add an event for this class")
                .accessibilityLabel("Add event")
            }
            if classEvents.isEmpty {
                CozyCard(palette: palette) {
                    Text("No upcoming events — add a review session, field trip, or game.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(classEvents) { event in
                    EventRowView(event: event, palette: palette) { actions.route = .editEvent(event) }
                }
            }
        }
    }

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Homework & tasks")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Menu {
                    Button("New task", systemImage: "checklist") { actions.route = .newReminderInClass(commitment) }
                    Button("Plan a project", systemImage: "calendar.badge.clock") { actions.route = .planProject(commitment) }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.primary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel("Add task or project")
            }
            if tasks.isEmpty {
                CozyCard(palette: palette) {
                    Text("No tasks yet — add homework or to-dos for this class.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(tasks) { task in
                    ReminderRowView(reminder: task, palette: palette) { actions.route = .editReminder(task) }
                }
            }
        }
    }
}
