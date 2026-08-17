import SwiftUI
import SwiftData
import AppKit

private enum GroupSection: String, CaseIterable, Identifiable {
    case chat, meetings, assignments, goal, freeTime
    var id: String { rawValue }
    var title: String {
        switch self {
        case .chat: return "Chat"
        case .meetings: return "Meetings"
        case .assignments: return "Assignments"
        case .goal: return "Goal"
        case .freeTime: return "Free time"
        }
    }
    var symbol: String {
        switch self {
        case .chat: return "bubble.left.and.bubble.right.fill"
        case .meetings: return "calendar"
        case .assignments: return "doc.text.fill"
        case .goal: return "target"
        case .freeTime: return "calendar.badge.clock"
        }
    }
}

struct GroupDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppActions.self) private var actions
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]
    @Query private var configs: [ScheduleConfig]
    @Query private var commitments: [Commitment]
    @Query private var exceptions: [SchoolDayException]

    let group: MeetGroup
    let palette: Palette
    var showsDoneButton = false

    @State private var draft = ""
    @State private var confirmingDelete = false
    @State private var confirmingLeave = false
    @State private var section: GroupSection?
    @State private var visitStart: Date = .distantPast
    @State private var viewedAt: [GroupSection: Date] = [:]
    @State private var seenActivityIDs: Set<PersistentIdentifier> = []

    private var myEmail: String { settingsList.first?.userEmail ?? "" }
    private var myName: String {
        let name = settingsList.first?.greetingName ?? ""
        if !name.isEmpty { return name }
        if !myEmail.isEmpty { return String(myEmail.prefix(while: { $0 != "@" })) }
        return "You"
    }

    private var ownerMember: GroupMember? { group.members.first { $0.role == .owner } }
    private var iAmOwner: Bool {
        if !myEmail.isEmpty { return ownerMember?.email.lowercased() == myEmail.lowercased() }
        return ownerMember?.name == myName
    }
    private var myMember: GroupMember? {
        if !myEmail.isEmpty, let mine = group.members.first(where: { $0.email.lowercased() == myEmail.lowercased() }) { return mine }
        return group.members.first { $0.name == myName }
    }
    private var myRole: GroupRole { myMember?.role ?? .viewer }
    private var canManage: Bool { iAmOwner || myRole.canManage }
    private var canPost: Bool { myRole.meets(group.whoCanPost) }
    private var canAdd: Bool { myRole.meets(group.whoCanAdd) }
    private var blockedEmails: Set<String> { Set((settingsList.first?.blockedEmails ?? []).map { $0.lowercased() }) }
    private var blockedNames: Set<String> {
        Set(group.members.filter { !$0.email.isEmpty && blockedEmails.contains($0.email.lowercased()) }.map { $0.name })
    }
    private var visibleMessages: [GroupMessage] {
        sortedMessages.filter { message in
            if !message.senderEmail.isEmpty, blockedEmails.contains(message.senderEmail.lowercased()) { return false }
            if blockedNames.contains(message.senderName) { return false }
            return true
        }
    }
    private func isBlocked(_ member: GroupMember) -> Bool {
        !member.email.isEmpty && blockedEmails.contains(member.email.lowercased())
    }
    private func canBlock(_ member: GroupMember) -> Bool {
        guard !member.email.isEmpty else { return false }
        if let me = myMember { return member.persistentModelID != me.persistentModelID }
        return true
    }
    private func toggleBlock(_ member: GroupMember) {
        guard let settings = settingsList.first, !member.email.isEmpty else { return }
        let email = member.email.lowercased()
        if let index = settings.blockedEmails.firstIndex(where: { $0.lowercased() == email }) {
            settings.blockedEmails.remove(at: index)
        } else {
            settings.blockedEmails.append(email)
        }
    }
    private var sharedMembers: [GroupMember] { group.members.filter { $0.didShareSchedule } }
    private var commonMask: Int { AvailabilityGrid.commonFree(sharedMembers.map { $0.freeMask }) }
    private var bestTimes: [(day: Int, block: Int)] {
        Array(AvailabilityGrid.meetableFreeCells(commonMask).prefix(8))
    }

    private var sortedMessages: [GroupMessage] { group.messages.sorted { $0.sentAt < $1.sentAt } }
    private var sortedMembers: [GroupMember] { group.members.sorted { $0.role.rank > $1.role.rank } }
    private var sortedEvents: [GroupEvent] { group.events.sorted { $0.date < $1.date } }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if let section {
                sectionView(section)
            } else {
                homeGrid
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.background)
        .onAppear {
            visitStart = group.lastSeenAt
            group.lastSeenAt = .now
        }
        .confirmationDialog("Delete “\(group.name)”? This removes it for you and can't be undone.",
                            isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete group", role: .destructive) { deleteGroup() }
            Button("Cancel", role: .cancel) { }
        }
        .confirmationDialog("Leave “\(group.name)”?",
                            isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("Leave group", role: .destructive) { leaveGroup() }
            Button("Cancel", role: .cancel) { }
        }
    }

    private var deleteSection: some View {
        Button(role: .destructive) { confirmingDelete = true } label: {
            Label("Delete group", systemImage: "trash")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(palette.danger)
        .accessibilityHint("Only the owner can delete this group")
    }

    private func deleteGroup() {
        tombstone("groups", group.uuid)
        context.delete(group)
        dismiss()
    }

    private func tombstone(_ table: String, _ uuid: String) {
        guard !uuid.isEmpty, let settings = settingsList.first else { return }
        let key = "\(table)|\(uuid)"
        if !settings.pendingDeletions.contains(key) { settings.pendingDeletions.append(key) }
    }

    private var leaveSection: some View {
        Button(role: .destructive) { confirmingLeave = true } label: {
            Label("Leave group", systemImage: "rectangle.portrait.and.arrow.right")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(palette.danger)
        .accessibilityHint("Removes this group from your list")
    }

    private func leaveGroup() {
        let mine = myMember
        let remaining = group.members.filter { $0.persistentModelID != mine?.persistentModelID }
        if let mine { tombstone("group_members", mine.uuid); context.delete(mine) }
        if remaining.isEmpty {
            if iAmOwner { tombstone("groups", group.uuid) }
            context.delete(group)
        }
        dismiss()
    }

    private var header: some View {
        HStack(spacing: 12) {
            if section != nil {
                Button { section = nil } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Back to \(group.name)")
            }
            Image(systemName: section?.symbol ?? group.symbolName)
                .font(.title2)
                .foregroundStyle(Color(hex: group.colorHex))
            VStack(alignment: .leading, spacing: 1) {
                Text(section?.title ?? group.name)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                Text(section == nil ? headerSubtitle : group.name)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            if canManage {
                Button { actions.route = .groupInvite(group) } label: { Label("Invite", systemImage: "person.badge.plus") }
                    .buttonStyle(.bordered)
                    .tint(palette.primary)
                    .accessibilityLabel("Invite people")
                Button { actions.route = .groupSettings(group) } label: { Image(systemName: "gearshape") }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Group settings")
            }
            if showsDoneButton {
                Button("Done", action: dismiss.callAsFunction)
            }
        }
        .padding()
    }

    @ViewBuilder
    private var aboutCard: some View {
        if !group.pinnedAnnouncement.isEmpty || !group.notes.isEmpty || !group.meetingInfo.isEmpty {
            CozyCard(palette: palette) {
                VStack(alignment: .leading, spacing: 8) {
                    if !group.pinnedAnnouncement.isEmpty {
                        Label(group.pinnedAnnouncement, systemImage: "pin.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.medium))
                            .foregroundStyle(palette.textPrimary)
                    }
                    if !group.notes.isEmpty {
                        Text(group.notes)
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    if !group.meetingInfo.isEmpty {
                        Label(group.meetingInfo, systemImage: "clock")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
        }
    }

    private func sectionHeader(_ title: String, add: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            Spacer()
            Button(action: add) {
                Image(systemName: "plus.circle.fill").foregroundStyle(palette.primary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add to \(title)")
        }
    }

    private func roleColor(_ role: GroupRole) -> Color {
        switch role {
        case .owner: return palette.primary
        case .organizer: return palette.celebrate
        case .member: return palette.secondary
        case .viewer: return palette.textSecondary
        case .pending: return palette.warning
        }
    }

    @ViewBuilder
    private var yourGradeCard: some View {
        if let grade = myMember?.grade, !grade.isEmpty {
            CozyCard(palette: palette) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title3)
                        .foregroundStyle(palette.celebrate)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Your grade")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        Text(grade)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(palette.textPrimary)
                    }
                    Spacer()
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Your grade: \(grade)")
        }
    }

    private var membersSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Members")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            ForEach(sortedMembers) { member in
                CozyCard(palette: palette) {
                    HStack {
                        Image(systemName: "person.circle.fill").foregroundStyle(palette.secondary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(member.name)
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                            if !member.title.isEmpty {
                                Text(member.title)
                                    .font(.system(.caption, design: .rounded).weight(.medium))
                                    .foregroundStyle(palette.primary)
                            }
                            if !member.email.isEmpty {
                                Text(member.email)
                                    .font(.system(.caption2, design: .rounded))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            if isBlocked(member) {
                                Text("Blocked — their messages and reminders are hidden")
                                    .font(.system(.caption2, design: .rounded).weight(.medium))
                                    .foregroundStyle(palette.danger)
                            }
                        }
                        Spacer()
                        Text(member.role.displayName)
                            .font(.system(.caption, design: .rounded).weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(roleColor(member.role).opacity(0.18))
                            .foregroundStyle(roleColor(member.role))
                            .clipShape(Capsule())
                        if !member.grade.isEmpty && (canManage || (!myEmail.isEmpty && member.email.lowercased() == myEmail.lowercased())) {
                            Text(member.grade)
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(palette.celebrate.opacity(0.2))
                                .foregroundStyle(palette.celebrate)
                                .clipShape(Capsule())
                                .accessibilityLabel("Grade: \(member.grade)")
                        }
                        if canBlock(member) {
                            Button { toggleBlock(member) } label: {
                                Image(systemName: isBlocked(member) ? "hand.raised.slash.fill" : "hand.raised")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(isBlocked(member) ? palette.danger : palette.textSecondary)
                            .help(isBlocked(member) ? "Unblock \(member.name)" : "Block \(member.name)")
                            .accessibilityLabel(isBlocked(member) ? "Unblock \(member.name)" : "Block \(member.name)")
                        }
                    }
                }
            }
        }
    }

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Meetings & events")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                if canAdd {
                    Button { actions.route = .groupAddEvent(group) } label: {
                        Image(systemName: "plus.circle.fill").foregroundStyle(palette.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add meeting")
                }
            }
            if sortedEvents.isEmpty {
                CozyCard(palette: palette) {
                    Text("No meetings yet. Add one — later, Meeter will suggest times when everyone's free.")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(sortedEvents) { event in
                    CozyCard(palette: palette) {
                        HStack {
                            Image(systemName: "calendar").foregroundStyle(palette.primary)
                            Text(event.title)
                                .font(.system(.body, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text(event.date, format: .dateTime.weekday().month().day().hour().minute())
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                            if canManage || (!myEmail.isEmpty && event.createdByEmail.lowercased() == myEmail.lowercased()) {
                                Button(role: .destructive) { deleteEvent(event) } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(palette.danger)
                                .accessibilityLabel("Delete \(event.title)")
                            }
                        }
                    }
                }
            }
        }
    }

    private func deleteEvent(_ event: GroupEvent) {
        tombstone("group_events", event.uuid)
        context.delete(event)
        Task { @MainActor in await GroupSync.push(context: context) }
    }

    private var sortedReminders: [GroupReminder] {
        group.reminders.sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    private func deleteGroupReminder(_ reminder: GroupReminder) {
        let uuid = reminder.uuid
        if !uuid.isEmpty {
            if let settings = settingsList.first, !settings.dismissedGroupReminderUUIDs.contains(uuid) {
                settings.dismissedGroupReminderUUIDs.append(uuid)
            }
            tombstone("group_reminders", uuid)
            let descriptor = FetchDescriptor<ReminderItem>(predicate: #Predicate { $0.sourceGroupReminderUUID == uuid })
            if let copies = try? context.fetch(descriptor) {
                for copy in copies { context.delete(copy) }
            }
        }
        context.delete(reminder)
        Task { @MainActor in await GroupSync.push(context: context) }
    }

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Assignments & reminders")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                if canAdd {
                    Button { actions.route = .groupAddReminder(group) } label: {
                        Image(systemName: "plus.circle.fill").foregroundStyle(palette.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Post an assignment or reminder")
                }
            }
            if sortedReminders.isEmpty {
                CozyCard(palette: palette) {
                    Text(canAdd
                         ? "Post homework, a project, or a quick note — it lands in your To-Do (everyone's once sync is on)."
                         : "No assignments posted yet.")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(sortedReminders) { reminder in
                    CozyCard(palette: palette) {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: reminder.isAssignment ? "doc.text.fill" : "bell.fill")
                                .foregroundStyle(palette.primary)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(reminder.title)
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                if let due = reminder.dueDate {
                                    Text(due, format: .dateTime.weekday().month().day().hour().minute())
                                        .font(.system(.caption, design: .rounded))
                                        .foregroundStyle(palette.textSecondary)
                                }
                                Text("Posted by \(reminder.createdByName.isEmpty ? "a member" : reminder.createdByName) · in your To-Do")
                                    .font(.system(.caption2, design: .rounded))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            if canManage {
                                Button(role: .destructive) { deleteGroupReminder(reminder) } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(palette.danger)
                                .accessibilityLabel("Delete \(reminder.title)")
                            }
                        }
                    }
                }
            }
        }
    }

    private var headerSubtitle: String {
        var parts = [group.kind.displayName, "\(group.members.count) member\(group.members.count == 1 ? "" : "s")"]
        if let className = group.commitment?.name { parts.append(className) }
        return parts.joined(separator: " · ")
    }

    private var shareStatus: String {
        let shared = sharedMembers.count
        let total = group.members.count
        if shared == 0 { return "No one's shared their free times yet." }
        if total <= 1 { return "You've shared your free times." }
        if shared == 1 { return "Only you've shared so far — invite classmates and overlaps appear here." }
        return "\(shared) of \(total) members shared."
    }

    private var availabilitySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Free time to meet")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            Text(shareStatus)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(palette.textSecondary)
            if let me = myMember, me.didShareSchedule {
                CozyCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 12) {
                        if bestTimes.isEmpty {
                            Text("No good shared windows right now — adjust your grid below, or wait for others to share.")
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                        } else {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(sharedMembers.count > 1 ? "When everyone's free" : "When you're free to meet")
                                    .font(.system(.caption, design: .rounded).weight(.semibold))
                                    .foregroundStyle(palette.textSecondary)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(Array(bestTimes.enumerated()), id: \.offset) { _, cell in
                                            Text(AvailabilityGrid.label(day: cell.day, block: cell.block))
                                                .font(.system(.caption, design: .rounded).weight(.medium))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(palette.success.opacity(0.16))
                                                .foregroundStyle(palette.success)
                                                .clipShape(Capsule())
                                        }
                                    }
                                }
                            }
                        }
                        Divider()
                        Text("Your week — green is when you're free, gray is busy. Tap any cell to flip it.")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        availabilityGrid(me)
                        HStack(spacing: 14) {
                            legendSwatch(palette.success.opacity(0.85), "Free")
                            legendSwatch(palette.border.opacity(0.6), "Busy")
                            Spacer()
                        }
                        Text("Columns are parts of the day: Early 6–8am · School 8am–3pm · After 3–6pm · Evening 6–10pm.")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        Button { shareMySchedule() } label: {
                            Label("Reset to my class schedule", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.bordered)
                        .tint(palette.primary)
                    }
                }
            } else {
                CozyCard(palette: palette) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Share your free times so the group can find a slot that works for everyone. Meeter fills your week from your class schedule — green where you're free, gray where you're busy — then you tap to fine-tune. When others share too, you'll see the times everyone overlaps.")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        Button { shareMySchedule() } label: {
                            Label("Share my free times", systemImage: "calendar.badge.clock")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                    }
                }
            }
        }
    }

    private func availabilityGrid(_ me: GroupMember) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text("").frame(width: 40)
                ForEach(Array(AvailabilityGrid.blocks.enumerated()), id: \.offset) { _, block in
                    Text(block.short)
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(0..<AvailabilityGrid.dayCount, id: \.self) { day in
                HStack(spacing: 4) {
                    Text(AvailabilityGrid.weekdayShort[day])
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                        .frame(width: 40, alignment: .leading)
                    ForEach(0..<AvailabilityGrid.blockCount, id: \.self) { block in
                        let free = AvailabilityGrid.isFree(me.freeMask, day: day, block: block)
                        Button { toggleCell(day: day, block: block) } label: {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(free ? palette.success.opacity(0.85) : palette.border.opacity(0.6))
                                .frame(height: 24)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(AvailabilityGrid.label(day: day, block: block)): \(free ? "free" : "busy")")
                    }
                }
            }
        }
    }

    private func legendSwatch(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 12, height: 12)
            Text(text)
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func shareMySchedule() {
        guard let me = myMember else { return }
        let firstTime = !me.didShareSchedule
        me.freeMask = AvailabilityPlanner.freeMaskFromSchedule(config: configs.first,
                                                               commitments: commitments,
                                                               exceptions: exceptions)
        me.didShareSchedule = true
        if firstTime {
            context.insert(GroupActivity(kind: .freeTime, summary: "\(myName) shared their free times", createdByEmail: myEmail, group: group))
            GroupActivityLog.prune(group, context: context)
        }
        group.lastSeenAt = .now
    }

    private func toggleCell(day: Int, block: Int) {
        guard let me = myMember else { return }
        me.freeMask = AvailabilityGrid.toggled(me.freeMask, day: day, block: block)
    }

    private func memberKey(_ member: GroupMember) -> String {
        !member.email.isEmpty ? member.email.lowercased() : member.name.lowercased()
    }

    private func toggleGoalDone(_ member: GroupMember) {
        let key = memberKey(member)
        if let index = group.goalDoneBy.firstIndex(of: key) {
            group.goalDoneBy.remove(at: index)
        } else {
            group.goalDoneBy.append(key)
            context.insert(GroupActivity(kind: .assignmentDone, summary: "\(member.name) finished the goal", createdByEmail: myEmail, group: group))
            GroupActivityLog.prune(group, context: context)
        }
        group.lastSeenAt = .now
    }

    @ViewBuilder
    private var commonGoalCard: some View {
        if !group.commonGoal.isEmpty {
            let total = group.members.count
            let done = group.members.filter { group.goalDoneBy.contains(memberKey($0)) }.count
            let fraction = total > 0 ? Double(done) / Double(total) : 0
            CozyCard(palette: palette) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Common goal", systemImage: "target")
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                    Text(group.commonGoal)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    ProgressView(value: fraction)
                        .tint(palette.success)
                    HStack {
                        Text(done == total && total > 0 ? "Everyone's done — nice work! 🎉" : "\(done) of \(total) done")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
                        if let me = myMember {
                            let iAmDone = group.goalDoneBy.contains(memberKey(me))
                            Button { toggleGoalDone(me) } label: {
                                Label(iAmDone ? "Done" : "Mark done",
                                      systemImage: iAmDone ? "checkmark.circle.fill" : "circle")
                            }
                            .buttonStyle(.bordered)
                            .tint(iAmDone ? palette.success : palette.primary)
                        }
                    }
                }
            }
        } else if canManage {
            CozyCard(palette: palette) {
                HStack(spacing: 10) {
                    Image(systemName: "target")
                        .foregroundStyle(palette.primary)
                        .accessibilityHidden(true)
                    Text("Set a shared goal in ⚙️ Settings — everyone can check it off together.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }

    private var homeGrid: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if myRole == .pending {
                    pendingCard
                    syncFooter
                    leaveSection
                } else {
                    aboutCard
                    yourGradeCard
                    joinRequestsSection
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 14)], alignment: .leading, spacing: 14) {
                        ForEach(GroupSection.allCases) { item in
                            Button { open(item) } label: { tile(item) }
                                .buttonStyle(.plain)
                        }
                    }
                    activityFeed
                    membersSection
                    syncFooter
                    if iAmOwner {
                        deleteSection
                    } else if myMember != nil {
                        leaveSection
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private var pendingRequests: [GroupMember] { group.members.filter { $0.role == .pending } }

    @ViewBuilder
    private var joinRequestsSection: some View {
        if iAmOwner && !pendingRequests.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Join requests")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                ForEach(pendingRequests) { member in
                    CozyCard(palette: palette) {
                        HStack(spacing: 10) {
                            Image(systemName: "hourglass")
                                .foregroundStyle(palette.warning)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(member.name)
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                if !member.email.isEmpty {
                                    Text(member.email)
                                        .font(.system(.caption2, design: .rounded))
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                            Spacer()
                            Button("Approve") { approveRequest(member) }
                                .buttonStyle(.borderedProminent)
                                .tint(palette.primary)
                            Button("Decline", role: .destructive) { declineRequest(member) }
                                .buttonStyle(.bordered)
                                .tint(palette.danger)
                        }
                    }
                }
            }
        }
    }

    private func approveRequest(_ member: GroupMember) {
        member.role = .member
        let gid = group.uuid
        let uid = member.userID
        context.insert(GroupActivity(kind: .joined, summary: "\(member.name) joined", createdByEmail: myEmail, group: group))
        GroupActivityLog.prune(group, context: context)
        group.lastSeenAt = .now
        Task { @MainActor in
            if !gid.isEmpty, !uid.isEmpty { _ = await Backend.shared.approveMember(groupID: gid, memberUserID: uid) }
            await GroupSync.push(context: context)
            await GroupSync.pull(context: context)
        }
    }

    private func declineRequest(_ member: GroupMember) {
        tombstone("group_members", member.uuid)
        context.delete(member)
        Task { @MainActor in await GroupSync.push(context: context) }
    }

    private var pendingCard: some View {
        CozyCard(palette: palette) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "hourglass")
                    .font(.title2)
                    .foregroundStyle(palette.warning)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Request sent")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Text("This group needs the owner's approval to join. You'll see its chat, meetings, and assignments as soon as they approve you. Leaving withdraws your request.")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var syncFooter: some View {
        let email = Backend.shared.signedInEmail ?? ""
        CozyCard(palette: palette) {
            if email.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "icloud.slash")
                        .foregroundStyle(palette.textSecondary)
                        .accessibilityHidden(true)
                    Text("Not signed in — this group stays on this Mac until you sign in to sync.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                    Spacer(minLength: 8)
                    Button("Sign in") { actions.route = .signIn }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.icloud")
                            .foregroundStyle(palette.success)
                            .accessibilityHidden(true)
                        Text("Signed in as \(email)")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        Spacer(minLength: 8)
                        Button { syncNow() } label: { Label("Sync now", systemImage: "arrow.triangle.2.circlepath") }
                            .buttonStyle(.bordered)
                            .tint(palette.primary)
                    }
                    if !Backend.shared.syncStatus.isEmpty {
                        Text(Backend.shared.syncStatus)
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }
        }
    }

    private func syncNow() {
        Task { @MainActor in
            await GroupSync.push(context: context)
            await GroupSync.pull(context: context)
            GroupReminderInbox.materialize(context: context)
        }
    }

    private func tile(_ item: GroupSection) -> some View {
        CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: item.symbol)
                    .font(.title2)
                    .foregroundStyle(palette.primary)
                    .accessibilityHidden(true)
                Text(item.title)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text(tileSubtitle(item))
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
        }
        .overlay(alignment: .topTrailing) {
            if hasNew(item) {
                Circle().fill(palette.danger).frame(width: 10, height: 10).padding(8)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.title), \(tileSubtitle(item))\(hasNew(item) ? ", new activity" : "")")
        .accessibilityHint("Opens \(item.title)")
    }

    private var sortedActivities: [GroupActivity] {
        group.activities.sorted { $0.createdAt > $1.createdAt }
    }

    private func sectionForKind(_ kind: GroupActivityKind) -> GroupSection? {
        switch kind {
        case .message: return .chat
        case .meeting: return .meetings
        case .assignment: return .assignments
        case .goal, .assignmentDone: return .goal
        case .freeTime: return .freeTime
        case .joined: return nil
        }
    }

    private func hasNew(_ item: GroupSection) -> Bool {
        let seen = max(visitStart, viewedAt[item] ?? .distantPast)
        let mine = myEmail.lowercased()
        return group.activities.contains { $0.createdAt > seen && sectionForKind($0.kind) == item && (mine.isEmpty || $0.createdByEmail.lowercased() != mine) }
    }

    private func open(_ item: GroupSection) {
        section = item
        viewedAt[item] = .now
        group.lastSeenAt = .now
    }

    private var activityFeed: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What's new")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            if sortedActivities.isEmpty {
                CozyCard(palette: palette) {
                    Text("No activity yet — chat, plan a meeting, or post an assignment to get things going.")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ForEach(sortedActivities.prefix(GroupActivityLog.keepCount)) { activity in
                    notificationRow(activity)
                }
            }
        }
    }

    private func notificationRow(_ activity: GroupActivity) -> some View {
        let mine = myEmail.lowercased()
        let unread = activity.createdAt > visitStart
            && (mine.isEmpty || activity.createdByEmail.lowercased() != mine)
            && !seenActivityIDs.contains(activity.persistentModelID)
        let target = sectionForKind(activity.kind)
        return Button {
            seenActivityIDs.insert(activity.persistentModelID)
            if let target { open(target) }
        } label: {
            CozyCard(palette: palette) {
                HStack(spacing: 10) {
                    Image(systemName: activity.kind.symbol)
                        .foregroundStyle(unread ? palette.danger : palette.primary)
                        .frame(width: 22)
                        .accessibilityHidden(true)
                    Text(activity.summary)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(2)
                    Spacer(minLength: 6)
                    Text(activity.createdAt.formatted(.relative(presentation: .named)))
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                    if unread {
                        Circle().fill(palette.danger).frame(width: 8, height: 8)
                    }
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(activity.summary)\(unread ? ", new" : "")")
    }

    private func tileSubtitle(_ item: GroupSection) -> String {
        switch item {
        case .chat:
            let count = visibleMessages.count
            return count == 0 ? "Say hi" : "\(count) message\(count == 1 ? "" : "s")"
        case .meetings:
            let count = sortedEvents.count
            return count == 0 ? "Plan one" : "\(count) scheduled"
        case .assignments:
            let count = sortedReminders.count
            return count == 0 ? "Nothing due" : "\(count) posted"
        case .goal:
            if group.commonGoal.isEmpty { return "Set one together" }
            let total = group.members.count
            let done = group.members.filter { group.goalDoneBy.contains(memberKey($0)) }.count
            return "\(done) of \(total) done"
        case .freeTime:
            let shared = sharedMembers.count
            return shared == 0 ? "Share yours" : "\(shared) shared"
        }
    }

    @ViewBuilder
    private func sectionView(_ item: GroupSection) -> some View {
        switch item {
        case .chat:
            chatContent
        case .meetings:
            sectionScroll { eventsSection }
        case .assignments:
            sectionScroll { remindersSection }
        case .goal:
            sectionScroll { goalContent }
        case .freeTime:
            sectionScroll { availabilitySection }
        }
    }

    private func sectionScroll<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                content()
            }
            .padding(20)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var goalContent: some View {
        commonGoalCard
        if group.commonGoal.isEmpty && !canManage {
            CozyCard(palette: palette) {
                Text("No shared goal yet. An organizer can set one in ⚙️ Settings.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private var chatContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if visibleMessages.isEmpty {
                        Text("No messages yet — say hi 👋")
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                            .padding(.top, 8)
                    } else {
                        ForEach(visibleMessages) { message in
                            messageBubble(message)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 860, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            Divider()
            chatBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func canDeleteMessage(_ message: GroupMessage) -> Bool {
        if message.isDeleted { return false }
        return !myEmail.isEmpty && message.senderEmail.lowercased() == myEmail.lowercased()
    }

    private func deleteMessage(_ message: GroupMessage) {
        if message.uuid.isEmpty {
            context.delete(message)
            return
        }
        message.isDeleted = true
        message.text = ""
        let uuid = message.uuid
        Task { @MainActor in
            await Backend.shared.markMessageDeleted(uuid: uuid)
            await GroupSync.push(context: context)
        }
    }

    private func displayName(for message: GroupMessage) -> String {
        if !message.senderEmail.isEmpty,
           let member = group.members.first(where: { $0.email.lowercased() == message.senderEmail.lowercased() }) {
            return member.name
        }
        return message.senderName
    }

    private func messageBubble(_ message: GroupMessage) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(displayName(for: message))
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(palette.textSecondary)
            HStack(alignment: .center, spacing: 8) {
                if message.isDeleted {
                    Label("Message deleted", systemImage: "trash.slash")
                        .font(.system(.callout, design: .rounded).italic())
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(palette.surface.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    Text(message.text)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(palette.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                if canDeleteMessage(message) {
                    Button(role: .destructive) { deleteMessage(message) } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(palette.textSecondary)
                    .help("Delete message")
                    .accessibilityLabel("Delete message from \(displayName(for: message))")
                }
            }
        }
        .frame(maxWidth: 780, alignment: .leading)
    }

    private var chatBar: some View {
        HStack(spacing: 8) {
            if canPost {
                MacTextField(placeholder: "Message", text: $draft, bordered: true, onSubmit: send)
                Button(action: send) {
                    Image(systemName: "paperplane.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.primary)
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Send message")
            } else {
                Text("You can view this group but can't post.")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(12)
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        let message = GroupMessage(text: text, senderName: myName, group: group)
        message.senderEmail = myEmail
        context.insert(message)
        context.insert(GroupActivity(kind: .message, summary: "\(myName): \(text)", createdByEmail: myEmail, group: group))
        GroupActivityLog.prune(group, context: context)
        group.lastSeenAt = .now
        draft = ""
        Task { @MainActor in await GroupSync.push(context: context) }
    }
}

struct InviteMembersView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]

    let group: MeetGroup
    let palette: Palette

    @State private var emailDraft = ""

    private var sortedInvites: [GroupInvite] { group.invites.sorted { $0.invitedAt < $1.invitedAt } }
    private var canInvite: Bool {
        let trimmed = emailDraft.trimmingCharacters(in: .whitespaces)
        return trimmed.contains("@") && trimmed.contains(".") && trimmed.count >= 5
    }

    private var inviteMessage: String {
        "Join my Meeter group “\(group.name)” — open Meeter, tap Groups ▸ Join, and enter code \(group.joinCode)."
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Invite people").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Add classmates by sharing this code. They enter it in Meeter to join — names aren't added by hand, so everyone in the list is a real member.")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                    CozyCard(palette: palette) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Invite code")
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                            Text(group.joinCode)
                                .font(.system(size: 30, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.textPrimary)
                                .textSelection(.enabled)
                        }
                    }
                    HStack(spacing: 10) {
                        Button { copy(group.joinCode) } label: { Label("Copy code", systemImage: "doc.on.doc") }
                            .buttonStyle(.bordered)
                            .tint(palette.primary)
                        Button { copy(inviteMessage) } label: { Label("Copy invite", systemImage: "square.and.arrow.up") }
                            .buttonStyle(.bordered)
                            .tint(palette.primary)
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Invite by email")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        HStack {
                            MacTextField(placeholder: "classmate@example.com", text: $emailDraft, bordered: true, onSubmit: addInvite)
                                .accessibilityLabel("Classmate's email")
                            Button("Invite", action: addInvite)
                                .disabled(!canInvite)
                        }
                        ForEach(sortedInvites) { invite in
                            HStack(spacing: 8) {
                                Image(systemName: "envelope")
                                    .foregroundStyle(palette.textSecondary)
                                    .accessibilityHidden(true)
                                Text(invite.email)
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                Spacer()
                                Text("Pending")
                                    .font(.system(.caption2, design: .rounded).weight(.medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(palette.warning.opacity(0.18))
                                    .foregroundStyle(palette.warning)
                                    .clipShape(Capsule())
                                Button(role: .destructive) { removeInvite(invite) } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(palette.danger)
                                .accessibilityLabel("Remove invite for \(invite.email)")
                            }
                        }
                    }
                    Text("Email invites are saved here and will be sent automatically when accounts turn on. Wait for further updates.")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack {
                Spacer()
                Button("Done", action: dismiss.callAsFunction)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 420, height: 560)
    }

    private func addInvite() {
        let email = emailDraft.trimmingCharacters(in: .whitespaces).lowercased()
        guard canInvite, !group.invites.contains(where: { $0.email == email }) else { return }
        context.insert(GroupInvite(email: email, group: group))
        emailDraft = ""
        Task { @MainActor in await GroupSync.push(context: context) }
    }

    private func removeInvite(_ invite: GroupInvite) {
        if !invite.uuid.isEmpty, let settings = settingsList.first {
            let key = "group_invites|\(invite.uuid)"
            if !settings.pendingDeletions.contains(key) { settings.pendingDeletions.append(key) }
        }
        context.delete(invite)
        Task { @MainActor in await GroupSync.push(context: context) }
    }

    private func copy(_ string: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
    }
}

struct AddEventView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]

    let group: MeetGroup
    let palette: Palette

    @State private var title = ""
    @State private var date = Date()

    private var sharedMembers: [GroupMember] { group.members.filter { $0.didShareSchedule } }
    private var suggestions: [(day: Int, block: Int)] {
        let mask = AvailabilityGrid.commonFree(sharedMembers.map { $0.freeMask })
        return Array(AvailabilityGrid.meetableFreeCells(mask).prefix(6))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Add meeting").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                MacTextField(placeholder: "Title", text: $title, focusOnAppear: true)
                DatePicker("When", selection: $date)
                if !suggestions.isEmpty {
                    Section(sharedMembers.count > 1 ? "When everyone's free" : "When you're free") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(Array(suggestions.enumerated()), id: \.offset) { _, cell in
                                    Button {
                                        if let suggested = MeetingTimeSuggestion.nextDate(day: cell.day, block: cell.block, asOf: .now) {
                                            date = suggested
                                        }
                                    } label: {
                                        Text(AvailabilityGrid.label(day: cell.day, block: cell.block))
                                            .font(.system(.caption, design: .rounded).weight(.medium))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(palette.success.opacity(0.16))
                                            .foregroundStyle(palette.success)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Suggest \(AvailabilityGrid.label(day: cell.day, block: cell.block))")
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Cancel", action: dismiss.callAsFunction)
                Button("Add", action: add)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding()
        }
        .frame(width: 380, height: suggestions.isEmpty ? 320 : 430)
    }

    private func add() {
        let clean = title.trimmingCharacters(in: .whitespaces)
        let event = GroupEvent(title: clean, date: date, group: group)
        event.createdByEmail = settingsList.first?.userEmail ?? ""
        context.insert(event)
        context.insert(GroupActivity(kind: .meeting, summary: "New meeting · \(clean)", createdByEmail: settingsList.first?.userEmail ?? "", group: group))
        GroupActivityLog.prune(group, context: context)
        group.lastSeenAt = .now
        try? context.save()
        Task { @MainActor in await GroupSync.push(context: context) }
        dismiss()
    }
}

struct AddGroupReminderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]

    let group: MeetGroup
    let palette: Palette

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date()
    @State private var isAssignment = true

    private var myEmail: String { settingsList.first?.userEmail ?? "" }
    private var myName: String {
        let name = settingsList.first?.greetingName ?? ""
        if !name.isEmpty { return name }
        if !myEmail.isEmpty { return String(myEmail.prefix(while: { $0 != "@" })) }
        return "You"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Post for the group").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("What's due") {
                    MacTextField(placeholder: "e.g. Read chapter 4", text: $title, focusOnAppear: true)
                    Toggle("It's an assignment", isOn: $isAssignment)
                }
                Section("When") {
                    Toggle("Has a due date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("Due", selection: $dueDate)
                    }
                }
                Section("Notes (optional)") {
                    MacTextEditor(placeholder: "Anything else to add", text: $notes)
                        .autocorrectionDisabled(true)
                }
                Section {
                    Text("For now this lands in your own To-Do; group-wide delivery turns on with sync. Members can remove it anytime, or block a spammer.")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Cancel", action: dismiss.callAsFunction)
                Button("Post", action: post)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding()
        }
        .frame(width: 420, height: 480)
    }

    private func post() {
        let reminder = GroupReminder(title: title.trimmingCharacters(in: .whitespaces),
                                     notes: notes,
                                     dueDate: hasDueDate ? dueDate : nil,
                                     isAssignment: isAssignment,
                                     createdByName: myName,
                                     createdByEmail: myEmail,
                                     group: group)
        reminder.uuid = UUID().uuidString.lowercased()
        context.insert(reminder)
        context.insert(GroupActivity(kind: .assignment, summary: "New assignment · \(reminder.title)", createdByEmail: myEmail, group: group))
        GroupActivityLog.prune(group, context: context)
        group.lastSeenAt = .now
        try? context.save()
        GroupReminderInbox.materialize(context: context)
        Task { @MainActor in await GroupSync.push(context: context) }
        dismiss()
    }
}
