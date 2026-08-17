import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.palette) private var palette
    @Environment(AppActions.self) private var actions
    @Query private var configs: [ScheduleConfig]
    @Query private var commitments: [Commitment]
    @Query private var exceptions: [SchoolDayException]
    @Query private var settingsList: [AppSettings]
    @Query private var reminders: [ReminderItem]
    @Query private var events: [EventItem]
    @Query private var groupEvents: [GroupEvent]

    private var config: ScheduleConfig? { configs.first }
    private var settings: AppSettings? { settingsList.first }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                conflictBanner
                scheduleSection
                eventsSection
                groupMeetingsSection
                remindersSection
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
    }

    private var greeting: String {
        let name = settings?.greetingName ?? ""
        return name.isEmpty ? "Hi there" : "Hi, \(name)"
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(greeting)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .foregroundStyle(palette.textPrimary)
            Text(dayLabel)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
    }

    private var dayLabel: String {
        guard let config else { return "Set up your schedule to begin" }
        let resolution = SchedulePlanner.resolution(for: .now, config: config, exceptions: exceptions)
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        let base = formatter.string(from: .now)
        if !resolution.isSchoolDay { return "\(base) · No school" }
        if let name = resolution.dayTypeName { return "\(base) · \(name) day" }
        return base
    }

    private var rows: [ScheduleRow] {
        guard let config else { return [] }
        return SchedulePlanner.rows(for: .now, config: config, commitments: commitments, exceptions: exceptions)
    }

    private var dueReminders: [ReminderItem] {
        reminders
            .filter { !$0.isDone }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today's classes")
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .foregroundStyle(palette.textPrimary)
            if rows.isEmpty {
                CozyCard(palette: palette) {
                    Text("Nothing scheduled. Enjoy the breathing room.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(rows) { row in
                    ScheduleRowView(row: row, palette: palette) { actions.route = .editCommitment(row.commitment) }
                }
            }
        }
    }

    private var upcomingConflicts: [DayConflict] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let horizon = calendar.date(byAdding: .day, value: 7, to: today) ?? today
        return AssessmentRadar.conflicts(events: events, reminders: reminders)
            .filter { $0.day >= today && $0.day <= horizon }
    }

    @ViewBuilder
    private var conflictBanner: some View {
        if !upcomingConflicts.isEmpty {
            CozyCard(palette: palette) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Busy days ahead", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(palette.warning)
                    ForEach(upcomingConflicts) { conflict in
                        Text("\(conflict.day.formatted(.dateTime.weekday(.wide).month().day())): \(conflict.titles.joined(separator: ", "))")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
        }
    }

    private var todaysEvents: [EventItem] {
        let calendar = Calendar.current
        return events
            .filter { calendar.isDate($0.date, inSameDayAs: .now) }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay && !rhs.isAllDay }
                return lhs.date < rhs.date
            }
    }

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Today's events")
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button { actions.route = .newEvent(nil) } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.primary)
                }
                .buttonStyle(.plain)
                .help("New event")
                .accessibilityLabel("New event")
            }
            if todaysEvents.isEmpty {
                CozyCard(palette: palette) {
                    Text("Nothing on the calendar today.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(todaysEvents) { event in
                    EventRowView(event: event, palette: palette) { actions.route = .editEvent(event) }
                }
            }
        }
    }

    private var todaysGroupMeetings: [GroupEvent] {
        let calendar = Calendar.current
        return groupEvents
            .filter { calendar.isDate($0.date, inSameDayAs: .now) }
            .sorted { $0.date < $1.date }
    }

    @ViewBuilder
    private var groupMeetingsSection: some View {
        if !todaysGroupMeetings.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Group meetings")
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                ForEach(todaysGroupMeetings) { meeting in
                    Button { if let group = meeting.group { actions.pendingGroup = group.persistentModelID } } label: {
                        CozyCard(palette: palette) {
                            HStack(spacing: 10) {
                                Image(systemName: meeting.group?.symbolName ?? "person.3.fill")
                                    .foregroundStyle(Color(hex: meeting.group?.colorHex ?? "5B7C99"))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(meeting.title)
                                        .font(.system(.body, design: .rounded))
                                        .foregroundStyle(palette.textPrimary)
                                    if let name = meeting.group?.name {
                                        Text(name)
                                            .font(.system(.caption, design: .rounded))
                                            .foregroundStyle(palette.textSecondary)
                                    }
                                }
                                Spacer()
                                Text(meeting.date.formatted(date: .omitted, time: .shortened))
                                    .font(.system(.caption, design: .rounded).monospacedDigit())
                                    .foregroundStyle(palette.textSecondary)
                            }
                            .contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Reminders")
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button { actions.route = .newReminder(nil) } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(palette.primary)
                }
                .buttonStyle(.plain)
                .help("New reminder")
                .accessibilityLabel("New reminder")
            }
            if dueReminders.isEmpty {
                CozyCard(palette: palette) {
                    Text(reminders.contains { $0.isDone && ($0.completedAt.map { Calendar.current.isDateInToday($0) } ?? false) } ? "You're done — go enjoy your free evening. 🌙" : "All caught up.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(dueReminders) { reminder in
                    ReminderRowView(reminder: reminder, palette: palette) { actions.route = .editReminder(reminder) }
                }
            }
        }
    }
}
