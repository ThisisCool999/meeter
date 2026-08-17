import SwiftUI
import SwiftData

struct WeekView: View {
    @Environment(\.palette) private var palette
    @Environment(AppActions.self) private var actions
    @Query private var configs: [ScheduleConfig]
    @Query private var commitments: [Commitment]
    @Query private var exceptions: [SchoolDayException]
    @Query private var events: [EventItem]
    @Query private var reminders: [ReminderItem]
    @Query private var groupEvents: [GroupEvent]

    private var config: ScheduleConfig? { configs.first }

    private var days: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("This week")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                Text("Tap any day to see its full schedule.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                HStack(spacing: 10) {
                    Button { actions.route = .scheduleSetup } label: {
                        Label("Edit schedule", systemImage: "calendar")
                            .font(.system(.subheadline, design: .rounded).weight(.medium))
                    }
                    Button { actions.route = .importCalendar } label: {
                        Label(exceptions.isEmpty ? "School calendar" : "Days off (\(exceptions.count))",
                              systemImage: "calendar.badge.checkmark")
                            .font(.system(.subheadline, design: .rounded).weight(.medium))
                    }
                }
                .buttonStyle(.bordered)
                .tint(palette.primary)
                ForEach(days, id: \.self) { day in
                    Button { actions.route = .daySchedule(day) } label: {
                        dayCard(day)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Opens this day's schedule")
                }
            }
            .padding(24)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
    }

    private var conflicts: [DayConflict] {
        AssessmentRadar.conflicts(events: events, reminders: reminders)
    }

    private func conflict(on day: Date) -> DayConflict? {
        conflicts.first { Calendar.current.isDate($0.day, inSameDayAs: day) }
    }

    private func eventsOn(_ day: Date) -> [EventItem] {
        let calendar = Calendar.current
        return events
            .filter { calendar.isDate($0.date, inSameDayAs: day) }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay && !rhs.isAllDay }
                return lhs.date < rhs.date
            }
    }

    private func groupMeetingsOn(_ day: Date) -> [GroupEvent] {
        let calendar = Calendar.current
        return groupEvents.filter { calendar.isDate($0.date, inSameDayAs: day) }.sorted { $0.date < $1.date }
    }

    @ViewBuilder
    private func dayCard(_ day: Date) -> some View {
        let rows = config.map { SchedulePlanner.rows(for: day, config: $0, commitments: commitments, exceptions: exceptions) } ?? []
        let dayEvents = eventsOn(day)
        CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(day, format: .dateTime.weekday(.wide).month().day())
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                        .accessibilityHidden(true)
                }
                if rows.isEmpty {
                    Text("No school")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                } else {
                    ForEach(rows) { row in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color(hex: row.commitment.colorHex))
                                .frame(width: 8, height: 8)
                            Text(row.commitment.name)
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text(TimeOfDay.label(minutes: row.startMinutes))
                                .font(.system(.caption, design: .rounded).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                }
                ForEach(dayEvents) { event in
                    HStack(spacing: 8) {
                        Image(systemName: "calendar")
                            .font(.caption2)
                            .foregroundStyle(Color(hex: event.colorHex))
                        Text(event.title)
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text(event.isAllDay ? "All day" : event.date.formatted(date: .omitted, time: .shortened))
                            .font(.system(.caption, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                ForEach(groupMeetingsOn(day)) { meeting in
                    HStack(spacing: 8) {
                        Image(systemName: "person.3.fill")
                            .font(.caption2)
                            .foregroundStyle(Color(hex: meeting.group?.colorHex ?? "5B7C99"))
                        Text(meeting.title)
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text(meeting.date.formatted(date: .omitted, time: .shortened))
                            .font(.system(.caption, design: .rounded).monospacedDigit())
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                if let conflict = conflict(on: day) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .accessibilityHidden(true)
                        Text("Heavy day: \(conflict.titles.count) assessments")
                            .font(.system(.caption, design: .rounded).weight(.semibold))
                    }
                    .foregroundStyle(palette.warning)
                }
            }
        }
    }
}
