import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(AppActions.self) private var actions
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]
    @Query private var exceptions: [SchoolDayException]
    @State private var showCalendar = false
    @State private var showSchedule = false
    @State private var showTutorial = false
    @State private var showSignIn = false
    @State private var notifInfo = ""
    @State private var confirmingReset = false
    @State private var resetNote = ""

    private var settings: AppSettings? { settingsList.first }

    var body: some View {
        Form {
            if let settings {
                Section("You") {
                    MacTextField(placeholder: "Name", text: binding(\.greetingName), bordered: true)
                }
                Section("Account") {
                    if settings.userEmail.isEmpty {
                        Button("Sign in with email…") { showSignIn = true }
                    } else {
                        Text("Signed in as \(settings.userEmail)")
                        Button("Manage account…") { showSignIn = true }
                    }
                    Text(Backend.shared.isConfigured
                         ? "Signing in syncs your groups with classmates across devices. New accounts confirm by email, and everyone sees only their own data."
                         : "Accounts aren't live yet — signing in saves your email on this Mac so your groups know it's you. Cross-user groups arrive in a future update.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Look") {
                    Picker("Theme", selection: themeBinding) {
                        ForEach(ThemeID.allCases) { theme in
                            Text(theme.displayName).tag(theme)
                        }
                    }
                }
                Section("Streaks & fun") {
                    Toggle("Streaks and mascot", isOn: binding(\.gamificationEnabled))
                    Picker("Streak goal", selection: goalBinding) {
                        ForEach(StreakGoalKind.allCases) { goal in
                            Text(goal.displayName).tag(goal)
                        }
                    }
                    Stepper("Grace days per month: \(settings.freezesPerMonth)", value: binding(\.freezesPerMonth), in: 0...10)
                }
                Section("Comfort") {
                    Toggle("Reduce motion", isOn: binding(\.reducedMotion))
                    Toggle("Easier-to-read spacing", isOn: binding(\.useDyslexiaFont))
                    Toggle("Higher contrast", isOn: binding(\.highContrast))
                    Text("Higher contrast deepens text and outlines; easier-to-read spacing opens up the lines.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Notifications") {
                    Button("Turn on notifications") {
                        Task {
                            await NotificationScheduler.shared.requestAuthorizationIfNeeded()
                            notifInfo = "Status: \(await NotificationScheduler.shared.authorizationStatusText())"
                            await NotificationScheduler.shared.refresh(context: context)
                        }
                    }
                    Button("Send a test notification (5s)") {
                        Task {
                            await NotificationScheduler.shared.sendTest()
                            notifInfo = "Status: \(await NotificationScheduler.shared.authorizationStatusText())"
                        }
                    }
                    if !notifInfo.isEmpty {
                        Text(notifInfo)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Text("Meeter shows reminders as macOS notifications, even when the app is closed. Turn them on, then any reminder with a due date will alert you. If nothing appears, check that Focus / Do Not Disturb isn't silencing them.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Study time") {
                    Stepper("Remind around \(settings.studyHour):00", value: binding(\.studyHour), in: 6...23)
                }
                Section("Schedule") {
                    Button("Set up my schedule…") { showSchedule = true }
                    Text("Choose weekly, A/B, or a numbered-day cycle and when it starts.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("School calendar") {
                    Button("Import holidays & days off…") { showCalendar = true }
                    Text(exceptions.isEmpty
                         ? "Import your school's .ics calendar so your rotation and streaks skip no-school days."
                         : "\(exceptions.count) no-school day\(exceptions.count == 1 ? "" : "s") set.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Help") {
                    Button("How Meeter works (tour)") { showTutorial = true }
                    Button("Show welcome screen again") { actions.showWelcome = true }
                }
                Section("Troubleshooting") {
                    Button("Fix groups sync (re-download from scratch)", role: .destructive) { confirmingReset = true }
                        .tint(.red)
                    Text(resetNote.isEmpty
                         ? "If you see a repeating \"Upload failed: members\" error, this clears your local copy of every group and re-downloads only the ones the server still has you in. It doesn't delete anything on the server."
                         : resetNote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Loading…")
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 540)
        .sheet(isPresented: $showCalendar) {
            CalendarImportView(palette: ThemeCatalog.palette(for: settings?.selectedTheme ?? .latte))
        }
        .sheet(isPresented: $showSchedule) {
            ScheduleSetupView(palette: ThemeCatalog.palette(for: settings?.selectedTheme ?? .latte))
        }
        .sheet(isPresented: $showTutorial) {
            TutorialView(palette: ThemeCatalog.palette(for: settings?.selectedTheme ?? .latte))
        }
        .sheet(isPresented: $showSignIn) {
            SignInView(palette: ThemeCatalog.palette(for: settings?.selectedTheme ?? .latte))
        }
        .confirmationDialog("Re-download your groups from scratch? This clears the local copy of every group on this Mac and pulls back only the ones the server still has you in. Nothing on the server is deleted.",
                            isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Re-download groups", role: .destructive) { resetGroups() }
            Button("Cancel", role: .cancel) { }
        }
    }

    private func resetGroups() {
        actions.pendingView = .today
        resetNote = "Cleared. Re-downloading…"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            GroupSync.resetLocalGroups(context: context)
            await GroupSync.pull(context: context)
            GroupReminderInbox.materialize(context: context)
            resetNote = "Done — your groups have been re-synced from the server."
        }
    }

    private func binding<Value>(_ keyPath: ReferenceWritableKeyPath<AppSettings, Value>, default fallback: Value) -> Binding<Value> {
        Binding(
            get: { settings?[keyPath: keyPath] ?? fallback },
            set: { settings?[keyPath: keyPath] = $0 }
        )
    }

    private func binding(_ keyPath: ReferenceWritableKeyPath<AppSettings, String>) -> Binding<String> {
        binding(keyPath, default: "")
    }

    private func binding(_ keyPath: ReferenceWritableKeyPath<AppSettings, Bool>) -> Binding<Bool> {
        binding(keyPath, default: false)
    }

    private func binding(_ keyPath: ReferenceWritableKeyPath<AppSettings, Int>) -> Binding<Int> {
        binding(keyPath, default: 0)
    }

    private var themeBinding: Binding<ThemeID> {
        Binding(get: { settings?.selectedTheme ?? .latte }, set: { settings?.selectedTheme = $0 })
    }

    private var goalBinding: Binding<StreakGoalKind> {
        Binding(get: { settings?.streakGoal ?? .showUp }, set: { settings?.streakGoal = $0 })
    }
}
