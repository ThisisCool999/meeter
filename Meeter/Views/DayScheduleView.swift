import SwiftUI
import SwiftData

struct DayScheduleView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var configs: [ScheduleConfig]
    @Query private var commitments: [Commitment]
    @Query private var exceptions: [SchoolDayException]
    @Query private var reminders: [ReminderItem]
    @Query private var events: [EventItem]

    let date: Date
    let palette: Palette

    @State private var route: EditorRoute?

    private var config: ScheduleConfig? { configs.first }

    private var resolution: DayTypeResolution? {
        guard let config else { return nil }
        return SchedulePlanner.resolution(for: date, config: config, exceptions: exceptions)
    }

    private var rows: [ScheduleRow] {
        guard let config else { return [] }
        return SchedulePlanner.rows(for: date, config: config, commitments: commitments, exceptions: exceptions)
    }

    private var dueThatDay: [ReminderItem] {
        let calendar = Calendar.current
        return reminders
            .filter { reminder in
                guard let due = reminder.dueDate else { return false }
                return calendar.isDate(due, inSameDayAs: date)
            }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    private var eventsThatDay: [EventItem] {
        let calendar = Calendar.current
        return events
            .filter { calendar.isDate($0.date, inSameDayAs: date) }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay && !rhs.isAllDay }
                return lhs.date < rhs.date
            }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    classesSection
                    eventsSection
                    remindersSection
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 460, height: 560)
        .background(palette.background)
        .sheet(item: $route) { editorView(for: $0, palette: palette) }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(date, format: .dateTime.weekday(.wide).month().day())
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                Text(dayTypeLabel)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Menu {
                Button("Add reminder for this day", systemImage: "checklist") { route = .newReminder(date) }
                Button("Add event for this day", systemImage: "calendar.badge.plus") { route = .newEvent(date) }
                Button("Add a class", systemImage: "book.closed") { route = .newSubject }
            } label: {
                Image(systemName: "plus")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel("Add to this day")
            Button("Done", action: dismiss.callAsFunction)
        }
        .padding()
    }

    private var dayTypeLabel: String {
        guard let resolution else { return "Set up your schedule first" }
        if !resolution.isSchoolDay { return "No school" }
        if let name = resolution.dayTypeName { return "\(name) day" }
        return "School day"
    }

    private var classesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Schedule")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            if rows.isEmpty {
                CozyCard(palette: palette) {
                    Text(resolution?.isSchoolDay == false ? "No school — enjoy the day off." : "No classes scheduled.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(rows) { row in
                    Button { route = .editCommitment(row.commitment) } label: {
                        dayRow(row)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func dayRow(_ row: ScheduleRow) -> some View {
        CozyCard(palette: palette) {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(hex: row.commitment.colorHex))
                    .frame(width: 6, height: 38)
                Image(systemName: row.commitment.symbolName)
                    .foregroundStyle(Color(hex: row.commitment.colorHex))
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.commitment.name)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    let room = row.slot.roomOverride ?? row.commitment.room
                    if !room.isEmpty {
                        Text(room)
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                Spacer()
                Text("\(TimeOfDay.label(minutes: row.startMinutes)) – \(TimeOfDay.label(minutes: row.endMinutes))")
                    .font(.system(.subheadline, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Events")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button { route = .newEvent(date) } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(palette.primary)
                }
                .buttonStyle(.plain)
                .help("Add event for this day")
                .accessibilityLabel("Add event")
            }
            if eventsThatDay.isEmpty {
                CozyCard(palette: palette) {
                    Text("No events. Tap + to add one.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(eventsThatDay) { event in
                    EventRowView(event: event, palette: palette) { route = .editEvent(event) }
                }
            }
        }
    }

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Due this day")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button { route = .newReminder(date) } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(palette.primary)
                }
                .buttonStyle(.plain)
                .help("Add reminder for this day")
                .accessibilityLabel("Add reminder")
            }
            if dueThatDay.isEmpty {
                CozyCard(palette: palette) {
                    Text("Nothing due. Tap + to add something for this day.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(dueThatDay) { reminder in
                    Button { route = .editReminder(reminder) } label: {
                        CozyCard(palette: palette) {
                            HStack(spacing: 10) {
                                Image(systemName: reminder.isDone ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(reminder.isDone ? palette.success : palette.textSecondary)
                                    .accessibilityLabel(reminder.isDone ? "Done" : "Not done")
                                Text(reminder.title)
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Opens reminder")
                }
            }
        }
    }
}
