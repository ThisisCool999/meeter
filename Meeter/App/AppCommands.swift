import SwiftUI
import SwiftData
import Observation

@Observable
final class AppActions {
    var route: EditorRoute?
    var pendingView: AppView?
    var pendingGroup: PersistentIdentifier?
    var showWelcome = true
}

struct AppMenuCommands: Commands {
    var actions: AppActions

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Reminder") { actions.route = .newReminder(nil) }
                .keyboardShortcut("n", modifiers: .command)
            Button("New Event") { actions.route = .newEvent(nil) }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            Button("New Subject") { actions.route = .newSubject }
                .keyboardShortcut("n", modifiers: [.command, .shift])
        }
        CommandMenu("Go") {
            Button("Today") { actions.pendingView = .today }
                .keyboardShortcut("1", modifiers: .command)
            Button("Week") { actions.pendingView = .week }
                .keyboardShortcut("2", modifiers: .command)
            Button("To-Do") { actions.pendingView = .todos }
                .keyboardShortcut("3", modifiers: .command)
            Button("Streak") { actions.pendingView = .streak }
                .keyboardShortcut("4", modifiers: .command)
            Button("Groups") { actions.pendingView = .groups }
                .keyboardShortcut("5", modifiers: .command)
            Button("Goals") { actions.pendingView = .goals }
                .keyboardShortcut("6", modifiers: .command)
            Button("Plan") { actions.pendingView = .plan }
                .keyboardShortcut("7", modifiers: .command)
            Divider()
            Button("Welcome Screen") { actions.showWelcome = true }
        }
        CommandGroup(replacing: .help) {
            Button("How Meeter Works") { actions.route = .tutorial }
                .keyboardShortcut("/", modifiers: .command)
        }
    }
}
