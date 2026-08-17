import SwiftUI
import SwiftData

struct PlanView: View {
    @Environment(\.palette) private var palette
    @Environment(AppActions.self) private var actions
    @Environment(\.modelContext) private var context
    @Query(sort: \ReminderItem.planOrder) private var allReminders: [ReminderItem]
    @Query private var settingsList: [AppSettings]
    @State private var draft = ""
    @State private var addTick = 0

    private var settings: AppSettings? { settingsList.first }

    private var plan: [ReminderItem] {
        allReminders.filter { $0.inPlan && !$0.isDone }
            .sorted { $0.planOrder != $1.planOrder ? $0.planOrder < $1.planOrder : $0.createdAt < $1.createdAt }
    }

    private var available: [ReminderItem] {
        allReminders.filter { !$0.inPlan && !$0.isDone }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    private var name: String {
        let trimmed = settings?.greetingName ?? ""
        return trimmed.isEmpty ? "" : trimmed
    }

    var body: some View {
        List {
            Section {
                header
                quickAdd
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if plan.isEmpty {
                Section {
                    emptyCard
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(plan) { item in
                        HStack(spacing: 8) {
                            Image(systemName: "line.3.horizontal")
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                                .accessibilityHidden(true)
                            ReminderRowView(reminder: item, palette: palette) { actions.route = .editReminder(item) }
                        }
                        .contextMenu {
                            Button("Remove from plan", systemImage: "minus.circle") { removeFromPlan(item) }
                        }
                    }
                    .onMove(perform: reorder)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                } header: {
                    sectionHeader("Today's focus")
                }
            }

            if !available.isEmpty {
                Section {
                    ForEach(available) { item in
                        pullRow(item)
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                } header: {
                    sectionHeader("Pull from your to-dos")
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 720, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(palette.textSecondary)
            .textCase(nil)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name.isEmpty ? "Plan" : "\(name)'s plan")
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .foregroundStyle(palette.textPrimary)
            Text(plan.isEmpty ? "Pick a few things to focus on today." : "Drag to reorder · check off as you go.")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
    }

    private var quickAdd: some View {
        CozyCard(palette: palette) {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(palette.primary)
                    .accessibilityHidden(true)
                MacTextField(placeholder: "Add to today's plan…", text: $draft, focusTick: addTick, onSubmit: add)
                    .accessibilityLabel("Add to plan")
                if !draft.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button("Add", action: add)
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                }
            }
        }
    }

    private var emptyCard: some View {
        CozyCard(palette: palette) {
            Text("Nothing in today's plan yet. Type above, or tap a to-do below to pull it in — then drag them into the order you'll tackle them.")
                .font(.system(.body, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
    }

    private func pullRow(_ item: ReminderItem) -> some View {
        Button { addToPlan(item) } label: {
            CozyCard(palette: palette) {
                HStack(spacing: 10) {
                    Image(systemName: "plus.circle")
                        .foregroundStyle(palette.primary)
                    Text(item.title)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    if let due = item.dueDate {
                        Text(due, format: .dateTime.month().day())
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add \(item.title) to today's plan")
    }

    private func add() {
        let title = draft.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        let item = ReminderItem(title: title)
        item.inPlan = true
        item.planOrder = nextOrder()
        context.insert(item)
        draft = ""
        addTick += 1
        Task { @MainActor in await NotificationScheduler.shared.refresh(context: context) }
    }

    private func addToPlan(_ item: ReminderItem) {
        item.inPlan = true
        item.planOrder = nextOrder()
    }

    private func removeFromPlan(_ item: ReminderItem) {
        item.inPlan = false
        item.planOrder = 0
    }

    private func nextOrder() -> Int {
        (plan.map(\.planOrder).max() ?? 0) + 1
    }

    private func reorder(_ indices: IndexSet, _ newOffset: Int) {
        var items = plan
        items.move(fromOffsets: indices, toOffset: newOffset)
        for (index, item) in items.enumerated() {
            item.planOrder = index
        }
    }
}
