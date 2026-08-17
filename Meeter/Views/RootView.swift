import SwiftUI
import SwiftData

enum Nav: Hashable {
    case view(AppView)
    case classTab(PersistentIdentifier)
    case groupTab(PersistentIdentifier)
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Query private var settingsList: [AppSettings]
    @Query private var configs: [ScheduleConfig]
    @Query(sort: \Commitment.name) private var commitments: [Commitment]
    @Query(sort: \MeetGroup.createdAt, order: .reverse) private var groups: [MeetGroup]

    @State private var nav: Nav? = .view(.today)

    private var settings: AppSettings? { settingsList.first }
    private var myEmail: String { settingsList.first?.userEmail ?? "" }
    private var visibleGroups: [MeetGroup] {
        let mine = myEmail.lowercased()
        if mine.isEmpty {
            return Backend.shared.isConfigured ? [] : groups
        }
        return groups.filter { group in
            group.members.contains { $0.email.lowercased() == mine }
        }
    }
    private var pendingInviteCount: Int {
        let mine = myEmail.lowercased()
        let joined = Set(groups
            .filter { group in group.members.contains { $0.email.lowercased() == mine } }
            .map { $0.uuid }
            .filter { !$0.isEmpty })
        return Backend.shared.pendingInvites.filter { !joined.contains($0.group_id) }.count
    }
    private let overview: [AppView] = [.today, .plan, .week, .todos, .grades, .streak, .goals, .service]

    var body: some View {
        @Bindable var actions = actions
        let theme = settings?.selectedTheme ?? .latte
        let highContrast = settings?.highContrast ?? false
        let base = ThemeCatalog.palette(for: theme)
        let palette = highContrast ? base.highContrastVariant(dark: theme.prefersDark) : base
        let flags = A11yFlags(
            reduceMotion: (settings?.reducedMotion ?? false) || systemReduceMotion,
            readableText: settings?.useDyslexiaFont ?? false,
            highContrast: highContrast
        )
        Group {
            if !(settings?.hasSeenTutorial ?? false) {
                TutorialView(palette: palette, onFinish: { settings?.hasSeenTutorial = true })
            } else if !(settings?.hasOnboarded ?? false) {
                ScheduleSetupView(palette: palette, forced: true)
            } else if actions.showWelcome {
                WelcomeView(palette: palette)
            } else {
                main(palette: palette)
            }
        }
        .environment(\.palette, palette)
        .environment(\.a11y, flags)
        .lineSpacing(flags.readableText ? 5 : 0)
        .tint(palette.primary)
        .preferredColorScheme(theme.prefersDark ? .dark : .light)
        .onAppear { seed() }
        .task {
            NotificationScheduler.shared.configure(container: context.container)
            await NotificationScheduler.shared.requestAuthorizationIfNeeded()
            await NotificationScheduler.shared.refresh(context: context)
            StreakRecorder.recordToday(context: context)
            await GroupSync.push(context: context)
            await GroupSync.pull(context: context)
            GroupReminderInbox.materialize(context: context)
            RecurringReminderPlanner.materialize(context: context)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                if Task.isCancelled { break }
                await GroupSync.push(context: context)
                await GroupSync.pull(context: context)
                GroupReminderInbox.materialize(context: context)
                RecurringReminderPlanner.materialize(context: context)
            }
        }
        .onChange(of: actions.pendingView) { _, newValue in
            if let newValue {
                nav = .view(newValue)
                actions.pendingView = nil
            }
        }
        .onChange(of: actions.pendingGroup) { _, newValue in
            if let newValue {
                nav = .groupTab(newValue)
                actions.pendingGroup = nil
            }
        }
        .onChange(of: settings?.userEmail) { _, _ in
            if case .groupTab = nav { nav = .view(.today) }
        }
        .sheet(item: $actions.route) { route in
            editorView(for: route, palette: palette)
        }
    }

    private func main(palette: Palette) -> some View {
        NavigationSplitView {
            List(selection: $nav) {
                Section("Overview") {
                    ForEach(overview) { item in
                        Label(item.title, systemImage: item.symbol)
                            .tag(Nav.view(item))
                    }
                }
                Section("Classes") {
                    ForEach(commitments) { commitment in
                        Label {
                            HStack(spacing: 6) {
                                Text(commitment.name)
                                if hasGroup(commitment) {
                                    Spacer(minLength: 4)
                                    Image(systemName: "person.3.fill")
                                        .font(.caption2)
                                        .foregroundStyle(palette.textSecondary)
                                        .accessibilityLabel("has a class group")
                                }
                            }
                        } icon: {
                            Image(systemName: commitment.symbolName)
                                .foregroundStyle(Color(hex: commitment.colorHex))
                        }
                        .tag(Nav.classTab(commitment.persistentModelID))
                    }
                    Button { actions.route = .newSubject } label: {
                        Label("Add class", systemImage: "plus")
                    }
                    .buttonStyle(.plain)
                }
                Section("Groups") {
                    Button { actions.route = .signIn } label: {
                        if myEmail.isEmpty {
                            Label("Sign in to sync", systemImage: "envelope.badge")
                        } else {
                            Label(myEmail, systemImage: "person.crop.circle.fill")
                        }
                    }
                    .buttonStyle(.plain)
                    if !myEmail.isEmpty {
                        Button { actions.route = .invites } label: {
                            HStack(spacing: 6) {
                                Label("Invites", systemImage: "envelope.open")
                                Spacer(minLength: 4)
                                if pendingInviteCount > 0 {
                                    Text("\(pendingInviteCount)")
                                        .font(.system(.caption2, design: .rounded).weight(.bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(palette.danger))
                                        .accessibilityLabel("\(pendingInviteCount) pending")
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(visibleGroups) { group in
                        Label {
                            HStack(spacing: 6) {
                                Text(group.name)
                                if isPendingApproval(group) {
                                    Spacer(minLength: 4)
                                    Image(systemName: "hourglass")
                                        .font(.caption2)
                                        .foregroundStyle(palette.textSecondary)
                                        .accessibilityLabel("waiting for the owner's approval")
                                } else if groupUnread(group) {
                                    Spacer(minLength: 4)
                                    Circle()
                                        .fill(palette.danger)
                                        .frame(width: 8, height: 8)
                                        .accessibilityLabel("new activity")
                                }
                            }
                        } icon: {
                            Image(systemName: group.symbolName)
                                .foregroundStyle(Color(hex: group.colorHex))
                        }
                        .tag(Nav.groupTab(group.persistentModelID))
                    }
                    if !myEmail.isEmpty || !Backend.shared.isConfigured {
                        Button { actions.route = .newGroup(nil) } label: {
                            Label("New group", systemImage: "plus")
                        }
                        .buttonStyle(.plain)
                        Button { actions.route = .joinGroup } label: {
                            Label("Join with code", systemImage: "qrcode.viewfinder")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
            .scrollContentBackground(.hidden)
            .background(palette.sidebar)
        } detail: {
            detail(palette: palette)
                .frame(minWidth: 420, minHeight: 360)
                .toolbar {
                    ToolbarItem {
                        Menu {
                            Button("New reminder", systemImage: "checklist") { actions.route = .newReminder(nil) }
                            Button("New event", systemImage: "calendar.badge.plus") { actions.route = .newEvent(nil) }
                            Button("Plan a project", systemImage: "calendar.badge.clock") { actions.route = .planProject(nil) }
                            Button("New subject", systemImage: "book.closed") { actions.route = .newSubject }
                            Button("New goal", systemImage: "target") { actions.route = .newGoal }
                            Button("Log service hours", systemImage: "hands.sparkles") { actions.route = .newServiceEntry }
                            Divider()
                            Button("Edit schedule", systemImage: "calendar") { actions.route = .scheduleSetup }
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                    ToolbarItem {
                        SettingsLink { Image(systemName: "gearshape") }
                            .help("Settings")
                            .accessibilityLabel("Settings")
                    }
                    ToolbarItem {
                        Button { actions.route = .tutorial } label: { Image(systemName: "questionmark.circle") }
                            .help("How Meeter works")
                            .accessibilityLabel("How Meeter works")
                    }
                }
        }
        .frame(minWidth: 720, minHeight: 440)
    }

    @ViewBuilder
    private func detail(palette: Palette) -> some View {
        switch nav ?? .view(.today) {
        case .view(let appView):
            switch appView {
            case .today: TodayView()
            case .plan: PlanView()
            case .week: WeekView()
            case .todos: TodosView()
            case .grades: GradesOverviewView()
            case .streak: StreakView()
            case .goals: GoalsView()
            case .service: ServiceLogView()
            case .groups: GroupsView()
            }
        case .classTab(let id):
            if let commitment = commitments.first(where: { $0.persistentModelID == id }) {
                ClassDetailView(commitment: commitment)
            } else {
                TodayView()
            }
        case .groupTab(let id):
            if let group = groups.first(where: { $0.persistentModelID == id }) {
                GroupDetailView(group: group, palette: palette)
                    .id(group.persistentModelID)
            } else {
                GroupsView()
            }
        }
    }

    private func hasGroup(_ commitment: Commitment) -> Bool {
        groups.contains { $0.commitment?.persistentModelID == commitment.persistentModelID }
    }

    private func groupUnread(_ group: MeetGroup) -> Bool {
        let mine = myEmail.lowercased()
        return group.activities.contains { activity in
            guard activity.createdAt > group.lastSeenAt else { return false }
            return mine.isEmpty || activity.createdByEmail.lowercased() != mine
        }
    }

    private func isPendingApproval(_ group: MeetGroup) -> Bool {
        let mine = myEmail.lowercased()
        guard !mine.isEmpty else { return false }
        return group.members.first { $0.email.lowercased() == mine }?.role == .pending
    }

    private func seed() {
        if settingsList.isEmpty {
            context.insert(AppSettings())
        }
        if configs.isEmpty {
            context.insert(ScheduleConfig(system: .abRotation, dayTypeNames: ["A", "B"]))
        }
    }
}
