import SwiftUI
import SwiftData

@main
struct MeeterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    let container: ModelContainer
    @State private var actions = AppActions()

    init() {
        do {
            container = try ModelContainer(
                for: ScheduleConfig.self, SchoolDayException.self, Commitment.self,
                MeetingSlot.self, ReminderItem.self, DayRecord.self, AppSettings.self,
                MeetGroup.self, GroupMember.self, GroupMessage.self, GroupEvent.self, GroupInvite.self, GroupReminder.self, GroupActivity.self,
                Goal.self, GradeCategory.self, GradeEntry.self, EventItem.self,
                MaterialItem.self, ServiceEntry.self, RecurringReminder.self
            )
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(actions)
        }
        .modelContainer(container)
        .defaultSize(width: 920, height: 640)
        .windowResizability(.contentMinSize)
        .commands {
            AppMenuCommands(actions: actions)
        }

        Settings {
            SettingsView()
                .modelContainer(container)
                .environment(actions)
        }
    }
}
