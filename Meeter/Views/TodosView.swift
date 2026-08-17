import SwiftUI
import SwiftData

struct TodosView: View {
    @Environment(\.palette) private var palette
    @Environment(AppActions.self) private var actions
    @Environment(\.modelContext) private var context
    @Query(sort: \ReminderItem.createdAt, order: .reverse) private var reminders: [ReminderItem]
    @Query private var settingsList: [AppSettings]
    @Query(sort: \RecurringReminder.createdAt) private var recurring: [RecurringReminder]
    @State private var addTick = 0
    @State private var draft = ""
    @State private var confirmingClear = false
    @State private var clearTarget: ClearTarget = .completed

    private enum ClearTarget { case completed, all }

    private var settings: AppSettings? { settingsList.first }

    private var open: [ReminderItem] {
        reminders
            .filter { !$0.isDone }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    private var done: [ReminderItem] {
        reminders
            .filter { $0.isDone }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                quickAdd
                if open.isEmpty && done.isEmpty {
                    emptyState
                } else {
                    if open.isEmpty {
                        allDoneCard
                    } else {
                        ForEach(open) { item in
                            ReminderRowView(reminder: item, palette: palette) { actions.route = .editReminder(item) }
                        }
                    }
                    if !done.isEmpty {
                        Text("Done")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                            .padding(.top, 6)
                        ForEach(done) { item in
                            ReminderRowView(reminder: item, palette: palette) { actions.route = .editReminder(item) }
                        }
                    }
                }
                repeatingSection
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
        .confirmationDialog(clearTarget == .all ? "Clear all to-dos? This deletes every to-do — done and not done — and can't be undone." : "Clear completed to-dos? This deletes the ones you've checked off.",
                            isPresented: $confirmingClear, titleVisibility: .visible) {
            Button(clearTarget == .all ? "Clear all" : "Clear completed", role: .destructive) {
                if clearTarget == .all { clearAll() } else { clearCompleted() }
            }
            Button("Cancel", role: .cancel) { }
        }
    }

    private var name: String {
        let trimmed = settings?.greetingName ?? ""
        return trimmed.isEmpty ? "" : trimmed
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name.isEmpty ? "To-do" : "\(name)'s to-do")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                Text(subtitle)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            if !reminders.isEmpty {
                Menu {
                    if !done.isEmpty {
                        Button("Clear completed", systemImage: "checkmark.circle") {
                            clearTarget = .completed
                            confirmingClear = true
                        }
                    }
                    Button("Clear all to-dos", systemImage: "trash", role: .destructive) {
                        clearTarget = .all
                        confirmingClear = true
                    }
                } label: {
                    Label("Clear", systemImage: "trash")
                        .font(.system(.subheadline, design: .rounded))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel("Clear to-dos")
            }
        }
    }

    private var subtitle: String {
        if open.isEmpty && done.isEmpty { return "Jot down the little things you want to get done." }
        if open.isEmpty { return "Everything's checked off — nice work." }
        let count = open.count
        let base = "\(count) thing\(count == 1 ? "" : "s") to get done"
        return done.isEmpty ? base : "\(base) · \(done.count) done"
    }

    private var quickAdd: some View {
        CozyCard(palette: palette) {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(palette.primary)
                    .accessibilityHidden(true)
                MacTextField(placeholder: "Add something to get done…", text: $draft, focusTick: addTick, onSubmit: add)
                    .accessibilityLabel("New to-do")
                if !draft.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button("Add", action: add)
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                }
            }
        }
    }

    private var emptyState: some View {
        CozyCard(palette: palette) {
            Text("Nothing here yet. Add a quick to-do above — like “email Ms. Rivera” or “pack gym clothes.” Tap one later to give it a due time or link it to a class.")
                .font(.system(.body, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
    }

    private var allDoneCard: some View {
        CozyCard(palette: palette) {
            Text("You're all caught up — enjoy it. 🌿")
                .font(.system(.body, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
    }

    @ViewBuilder
    private var repeatingSection: some View {
        if !recurring.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Repeating")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.top, 6)
                ForEach(recurring) { template in
                    CozyCard(palette: palette) {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(palette.primary)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(template.title)
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                Text(summary(template))
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                RecurringReminderPlanner.stop(template, context: context)
                            } label: {
                                Text("Stop")
                            }
                            .font(.system(.caption, design: .rounded))
                            .tint(palette.danger)
                            .accessibilityLabel("Stop repeating \(template.title)")
                        }
                    }
                }
            }
        }
    }

    private func summary(_ template: RecurringReminder) -> String {
        let time = TimeOfDay.label(minutes: template.hour * 60 + template.minute)
        let cadence: String
        switch template.kind {
        case .none: cadence = "off"
        case .daily: cadence = "Every day"
        case .schoolDays: cadence = "Every school day"
        case .weekly:
            let symbols = Calendar.current.weekdaySymbols
            let idx = (template.weekday ?? 1) - 1
            let name = (idx >= 0 && idx < symbols.count) ? symbols[idx] : "week"
            cadence = "Every \(name)"
        case .dayType:
            cadence = "Every rotation day \((template.dayTypeIndex ?? 0) + 1)"
        }
        return "\(cadence) · \(time)"
    }

    private func add() {
        let title = draft.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        context.insert(ReminderItem(title: title))
        draft = ""
        addTick += 1
        Task { @MainActor in await NotificationScheduler.shared.refresh(context: context) }
    }

    private func clearCompleted() {
        dismissGroupSourced(done)
        for item in done { context.delete(item) }
        Task { @MainActor in await NotificationScheduler.shared.refresh(context: context) }
    }

    private func clearAll() {
        dismissGroupSourced(reminders)
        for item in reminders { context.delete(item) }
        Task { @MainActor in await NotificationScheduler.shared.refresh(context: context) }
    }

    private func dismissGroupSourced(_ items: [ReminderItem]) {
        guard let settings else { return }
        for item in items where !item.sourceGroupReminderUUID.isEmpty {
            if !settings.dismissedGroupReminderUUIDs.contains(item.sourceGroupReminderUUID) {
                settings.dismissedGroupReminderUUIDs.append(item.sourceGroupReminderUUID)
            }
        }
    }
}
