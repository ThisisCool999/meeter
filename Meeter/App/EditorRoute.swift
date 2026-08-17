import SwiftUI

enum EditorRoute: Identifiable {
    case newReminder(Date?)
    case newReminderInClass(Commitment)
    case editReminder(ReminderItem)
    case newSubject
    case editCommitment(Commitment)
    case newGoal
    case editGoal(Goal)
    case newGradeCategory(Commitment)
    case newGradeEntry(Commitment)
    case importCalendar
    case scheduleSetup
    case newEvent(Date?)
    case newEventInClass(Commitment)
    case editEvent(EventItem)
    case newServiceEntry
    case editServiceEntry(ServiceEntry)
    case planProject(Commitment?)
    case tutorial
    case newGroup(Commitment?)
    case groupInvite(MeetGroup)
    case groupAddEvent(MeetGroup)
    case groupAddReminder(MeetGroup)
    case groupSettings(MeetGroup)
    case joinGroup
    case invites
    case signIn
    case daySchedule(Date)

    var id: String {
        switch self {
        case .newReminder(let date): return "newReminder-\(date?.timeIntervalSinceReferenceDate ?? 0)"
        case .newReminderInClass(let commitment): return "newReminderInClass-\(commitment.persistentModelID.hashValue)"
        case .editReminder(let reminder): return "editReminder-\(reminder.persistentModelID.hashValue)"
        case .newSubject: return "newSubject"
        case .editCommitment(let commitment): return "editCommitment-\(commitment.persistentModelID.hashValue)"
        case .newGoal: return "newGoal"
        case .editGoal(let goal): return "editGoal-\(goal.persistentModelID.hashValue)"
        case .newGradeCategory(let commitment): return "newGradeCategory-\(commitment.persistentModelID.hashValue)"
        case .newGradeEntry(let commitment): return "newGradeEntry-\(commitment.persistentModelID.hashValue)"
        case .importCalendar: return "importCalendar"
        case .scheduleSetup: return "scheduleSetup"
        case .newEvent(let date): return "newEvent-\(date?.timeIntervalSinceReferenceDate ?? 0)"
        case .newEventInClass(let commitment): return "newEventInClass-\(commitment.persistentModelID.hashValue)"
        case .editEvent(let event): return "editEvent-\(event.persistentModelID.hashValue)"
        case .newServiceEntry: return "newServiceEntry"
        case .editServiceEntry(let entry): return "editServiceEntry-\(entry.persistentModelID.hashValue)"
        case .planProject(let commitment): return "planProject-\(commitment?.persistentModelID.hashValue ?? 0)"
        case .tutorial: return "tutorial"
        case .newGroup(let commitment): return "newGroup-\(commitment?.persistentModelID.hashValue ?? 0)"
        case .groupInvite(let group): return "groupInvite-\(group.persistentModelID.hashValue)"
        case .groupAddEvent(let group): return "groupAddEvent-\(group.persistentModelID.hashValue)"
        case .groupAddReminder(let group): return "groupAddReminder-\(group.persistentModelID.hashValue)"
        case .groupSettings(let group): return "groupSettings-\(group.persistentModelID.hashValue)"
        case .joinGroup: return "joinGroup"
        case .invites: return "invites"
        case .signIn: return "signIn"
        case .daySchedule(let date): return "daySchedule-\(date.timeIntervalSinceReferenceDate)"
        }
    }
}

@ViewBuilder
func editorView(for route: EditorRoute, palette: Palette) -> some View {
    switch route {
    case .newReminder(let date):
        ReminderEditor(existing: nil, defaultDueDate: date, palette: palette)
    case .newReminderInClass(let commitment):
        ReminderEditor(existing: nil, defaultCommitment: commitment, palette: palette)
    case .editReminder(let reminder):
        ReminderEditor(existing: reminder, palette: palette)
    case .newSubject:
        CommitmentEditor(existing: nil, palette: palette)
    case .editCommitment(let commitment):
        CommitmentEditor(existing: commitment, palette: palette)
    case .newGoal:
        GoalEditor(existing: nil, palette: palette)
    case .editGoal(let goal):
        GoalEditor(existing: goal, palette: palette)
    case .newGradeCategory(let commitment):
        GradeCategoryEditor(commitment: commitment, palette: palette)
    case .newGradeEntry(let commitment):
        GradeEntryEditor(commitment: commitment, palette: palette)
    case .importCalendar:
        CalendarImportView(palette: palette)
    case .scheduleSetup:
        ScheduleSetupView(palette: palette)
    case .newEvent(let date):
        EventEditor(existing: nil, defaultDate: date, palette: palette)
    case .newEventInClass(let commitment):
        EventEditor(existing: nil, defaultCommitment: commitment, palette: palette)
    case .editEvent(let event):
        EventEditor(existing: event, palette: palette)
    case .newServiceEntry:
        ServiceEntryEditor(existing: nil, palette: palette)
    case .editServiceEntry(let entry):
        ServiceEntryEditor(existing: entry, palette: palette)
    case .planProject(let commitment):
        ProjectPlannerView(defaultCommitment: commitment, palette: palette)
    case .tutorial:
        TutorialView(palette: palette)
    case .newGroup(let commitment):
        CreateGroupView(palette: palette, defaultCommitment: commitment)
    case .groupInvite(let group):
        InviteMembersView(group: group, palette: palette)
    case .groupAddEvent(let group):
        AddEventView(group: group, palette: palette)
    case .groupAddReminder(let group):
        AddGroupReminderView(group: group, palette: palette)
    case .groupSettings(let group):
        GroupSettingsView(group: group, palette: palette)
    case .joinGroup:
        JoinGroupView(palette: palette)
    case .invites:
        InvitesView(palette: palette)
    case .signIn:
        SignInView(palette: palette)
    case .daySchedule(let date):
        DayScheduleView(date: date, palette: palette)
    }
}
