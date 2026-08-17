import SwiftUI

struct CozyCard<Content: View>: View {
    let palette: Palette
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
    }
}

struct ScheduleRowView: View {
    let row: ScheduleRow
    let palette: Palette
    var onOpen: () -> Void = {}

    var body: some View {
        Button(action: onOpen) {
            CozyCard(palette: palette) {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(hex: row.commitment.colorHex))
                        .frame(width: 6, height: 40)
                    Image(systemName: row.commitment.symbolName)
                        .font(.title3)
                        .foregroundStyle(Color(hex: row.commitment.colorHex))
                        .frame(width: 28)
                        .accessibilityHidden(true)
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
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens class details")
    }
}

struct ReminderRowView: View {
    @Environment(\.modelContext) private var context
    let reminder: ReminderItem
    let palette: Palette
    var onOpen: () -> Void = {}

    var body: some View {
        CozyCard(palette: palette) {
            HStack(spacing: 12) {
                Button(action: toggle) {
                    Image(systemName: reminder.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(reminder.isDone ? palette.success : palette.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(reminder.isDone ? "Mark not done" : "Mark done")
                Button(action: onOpen) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                if !reminder.sourceRecurringUUID.isEmpty {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.system(.caption, design: .rounded))
                                        .foregroundStyle(palette.textSecondary)
                                        .accessibilityLabel("Repeats")
                                }
                                Text(reminder.title)
                                    .font(.system(.headline, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                    .strikethrough(reminder.isDone)
                            }
                            if let due = reminder.dueDate {
                                Text(due, format: .dateTime.weekday().month().day().hour().minute())
                                    .font(.system(.subheadline, design: .rounded))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            PayoffChip(reminder: reminder, palette: palette)
                        }
                        Spacer()
                        if !reminder.sourceGroupName.isEmpty {
                            Label(reminder.sourceGroupName, systemImage: "person.3.fill")
                                .font(.system(.caption2, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(palette.secondary.opacity(0.18))
                                .clipShape(Capsule())
                                .foregroundStyle(palette.textPrimary)
                        }
                        if let commitment = reminder.commitment {
                            Text(commitment.name)
                                .font(.system(.caption, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color(hex: commitment.colorHex).opacity(0.18))
                                .clipShape(Capsule())
                                .foregroundStyle(palette.textPrimary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Opens reminder")
            }
        }
    }

    private func toggle() {
        reminder.isDone.toggle()
        reminder.completedAt = reminder.isDone ? .now : nil
        if reminder.isDone { reminder.snoozeUntil = nil }
        StreakRecorder.recordToday(context: context)
        Task { @MainActor in await NotificationScheduler.shared.refresh(context: context) }
    }
}

struct EventRowView: View {
    let event: EventItem
    let palette: Palette
    var onOpen: () -> Void = {}

    var body: some View {
        Button(action: onOpen) {
            CozyCard(palette: palette) {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(hex: event.colorHex))
                        .frame(width: 6, height: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.title)
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                        Text(timeLabel)
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        if !event.location.isEmpty {
                            Label(event.location, systemImage: "mappin.and.ellipse")
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                    Spacer()
                    if let commitment = event.commitment {
                        Text(commitment.name)
                            .font(.system(.caption, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(hex: commitment.colorHex).opacity(0.18))
                            .clipShape(Capsule())
                            .foregroundStyle(palette.textPrimary)
                    }
                    if event.remindMe {
                        Image(systemName: "bell.fill")
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens event")
    }

    private var timeLabel: String {
        if event.isAllDay { return "All day" }
        let start = event.date.formatted(date: .omitted, time: .shortened)
        if let end = event.endDate {
            return "\(start) – \(end.formatted(date: .omitted, time: .shortened))"
        }
        return start
    }
}

struct StatBubble: View {
    let title: String
    let value: String
    let palette: Palette

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(palette.textPrimary)
            Text(title)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}
