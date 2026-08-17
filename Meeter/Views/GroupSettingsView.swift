import SwiftUI
import SwiftData

struct GroupSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]
    @Bindable var group: MeetGroup
    let palette: Palette

    @State private var snapshot: GroupSnapshot?
    @State private var memberToRemove: GroupMember?
    @State private var bulkGrade = ""
    @State private var dirtyGrades: Set<PersistentIdentifier> = []

    private let symbols = ["person.3.fill", "book.closed", "sportscourt", "music.note", "theatermasks", "flask", "globe.americas", "gamecontroller", "paintpalette", "leaf"]

    private var myEmail: String { settingsList.first?.userEmail ?? "" }
    private var iAmOwner: Bool {
        guard let owner = group.members.first(where: { $0.role == .owner }) else { return false }
        return !myEmail.isEmpty && owner.email.lowercased() == myEmail.lowercased()
    }
    private var sortedMembers: [GroupMember] { group.members.sorted { $0.role.rank > $1.role.rank } }
    private var iCanGrade: Bool {
        guard let me = group.members.first(where: { isMe($0) }) else { return false }
        return me.role == .owner || me.role == .organizer
    }

    private var kindBinding: Binding<GroupKind> { Binding(get: { group.kind }, set: { group.kind = $0 }) }
    private var postBinding: Binding<GroupRole> { Binding(get: { group.whoCanPost }, set: { group.whoCanPost = $0 }) }
    private var addBinding: Binding<GroupRole> { Binding(get: { group.whoCanAdd }, set: { group.whoCanAdd = $0 }) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Group settings").font(.system(.headline, design: .rounded))
                Spacer()
                Button("Cancel", action: cancel)
                Button("Done", action: dismiss.callAsFunction)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
            }
            .padding()
            Divider()
            Form {
                Section("Basics") {
                    MacTextField(placeholder: "Name", text: $group.name)
                    Picker("Type", selection: kindBinding) {
                        ForEach(GroupKind.allCases) { option in Text(option.displayName).tag(option) }
                    }
                    MacTextEditor(placeholder: "Description", text: $group.notes)
                    MacTextEditor(placeholder: "When & where you meet", text: $group.meetingInfo)
                    MacTextEditor(placeholder: "Pinned announcement", text: $group.pinnedAnnouncement)
                }
                Section("Color") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(SubjectPalette.swatches) { swatch in
                                Button { group.colorHex = swatch.hex } label: {
                                    Circle()
                                        .fill(Color(hex: swatch.hex))
                                        .frame(width: 26, height: 26)
                                        .overlay(Circle().strokeBorder(palette.textPrimary, lineWidth: group.colorHex == swatch.hex ? 2 : 0))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(swatch.name) color")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Icon") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(symbols, id: \.self) { symbol in
                                Button { group.symbolName = symbol } label: {
                                    Image(systemName: symbol)
                                        .font(.title3)
                                        .foregroundStyle(group.symbolName == symbol ? palette.primary : palette.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(symbol.replacingOccurrences(of: ".", with: " ")) icon")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Who can do what") {
                    Picker("Post in chat", selection: postBinding) {
                        Text("Any member").tag(GroupRole.member)
                        Text("Organizers & owner").tag(GroupRole.organizer)
                        Text("Owner only").tag(GroupRole.owner)
                    }
                    Picker("Add events & reminders", selection: addBinding) {
                        Text("Any member").tag(GroupRole.member)
                        Text("Organizers & owner").tag(GroupRole.organizer)
                        Text("Owner only").tag(GroupRole.owner)
                    }
                }
                Section("Joining & privacy") {
                    Toggle("Require approval to join", isOn: $group.requiresApproval)
                    Toggle("Members can see the roster", isOn: $group.rosterVisible)
                    Toggle("Share free/busy for meeting times", isOn: $group.freeBusyShared)
                }
                Section("Common goal") {
                    MacTextEditor(placeholder: "e.g. Everyone turns in the permission slip", text: $group.commonGoal)
                        .autocorrectionDisabled(true)
                    if !group.commonGoal.isEmpty {
                        Text("Members check this off in the group; the bar fills as everyone completes it.")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                Section("Members") {
                    if !iAmOwner {
                        Text("Only the owner can change roles and ownership.")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    ForEach(sortedMembers) { member in
                        memberRow(member)
                    }
                }
                if iCanGrade {
                    Section("Grades") {
                        Text("Give each student a grade — anything (A, 90%, Pass). Each member sees only their own. Press ↵ to save.")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        let gradeable = sortedMembers.filter { $0.role == .member }
                        HStack {
                            MacTextField(placeholder: "Same grade for everyone…", text: $bulkGrade, bordered: true)
                            Button("Apply to all") { gradeAll() }
                                .disabled(bulkGrade.trimmingCharacters(in: .whitespaces).isEmpty || gradeable.isEmpty)
                        }
                        if gradeable.isEmpty {
                            Text("No students to grade yet — members you invite will appear here.")
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                        }
                        ForEach(gradeable) { member in
                            HStack {
                                Text(member.name)
                                    .font(.system(.subheadline, design: .rounded))
                                    .foregroundStyle(palette.textPrimary)
                                Spacer()
                                MacTextField(placeholder: "—", text: gradeBinding(member), bordered: true, alignment: .right, onSubmit: { commitGrade(member) })
                                    .frame(width: 120)
                                    .accessibilityLabel("Grade for \(member.name)")
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 460, height: 640)
        .onAppear { takeSnapshot() }
        .onDisappear { flushGrades(); Task { @MainActor in await GroupSync.push(context: context) } }
        .confirmationDialog("Remove \(memberToRemove?.name ?? "this member") from the group? This happens now — Cancel won't undo it.",
                            isPresented: Binding(get: { memberToRemove != nil }, set: { if !$0 { memberToRemove = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let member = memberToRemove {
                    tombstone("group_members", member.uuid)
                    context.delete(member)
                    Task { @MainActor in await GroupSync.push(context: context) }
                }
                memberToRemove = nil
            }
            Button("Cancel", role: .cancel) { memberToRemove = nil }
        }
    }

    private func memberRow(_ member: GroupMember) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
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
                if member.role == .pending {
                    Text("Pending")
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(palette.warning)
                    if iAmOwner {
                        Button("Approve") { approve(member) }
                            .font(.system(.caption, design: .rounded))
                            .buttonStyle(.borderedProminent)
                            .tint(palette.primary)
                    }
                } else if iAmOwner && member.role != .owner {
                    Picker("", selection: roleBinding(member)) {
                        Text("Organizer").tag(GroupRole.organizer)
                        Text("Member").tag(GroupRole.member)
                        Text("Viewer").tag(GroupRole.viewer)
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("Role for \(member.name)")
                } else {
                    Text(member.role.displayName)
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            if iAmOwner || isMe(member) {
                MacTextField(placeholder: "Title (e.g. President)", text: titleBinding(member), bordered: true)
                    .accessibilityLabel("Title for \(member.name)")
            } else if !member.title.isEmpty {
                Text(member.title)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
            if iAmOwner && member.role != .owner {
                HStack {
                    Button("Make owner") { transferOwnership(to: member) }
                        .font(.system(.caption, design: .rounded))
                    Spacer()
                    Button(role: .destructive) { memberToRemove = member } label: { Text("Remove") }
                        .font(.system(.caption, design: .rounded))
                        .tint(palette.danger)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func isMe(_ member: GroupMember) -> Bool {
        !myEmail.isEmpty && member.email.lowercased() == myEmail.lowercased()
    }

    private func tombstone(_ table: String, _ uuid: String) {
        guard !uuid.isEmpty, let settings = settingsList.first else { return }
        let key = "\(table)|\(uuid)"
        if !settings.pendingDeletions.contains(key) { settings.pendingDeletions.append(key) }
    }

    private func approve(_ member: GroupMember) {
        member.role = .member
        let gid = group.uuid
        let uid = member.userID
        Task { @MainActor in
            if !gid.isEmpty, !uid.isEmpty { _ = await Backend.shared.approveMember(groupID: gid, memberUserID: uid) }
            await GroupSync.push(context: context)
            await GroupSync.pull(context: context)
        }
    }

    private func roleBinding(_ member: GroupMember) -> Binding<GroupRole> {
        Binding(get: { member.role }, set: { newRole in
            member.role = newRole
            member.needsPush = true
            let gid = group.uuid
            let uid = member.userID
            guard !gid.isEmpty, !uid.isEmpty else { return }
            let title = member.title
            Task { @MainActor in
                if await Backend.shared.updateMember(groupID: gid, memberUserID: uid, role: newRole.rawValue, title: title) {
                    member.needsPush = false
                }
            }
        })
    }
    private func titleBinding(_ member: GroupMember) -> Binding<String> {
        Binding(get: { member.title }, set: {
            member.title = $0
            member.needsPush = true
        })
    }

    private func transferOwnership(to member: GroupMember) {
        let gid = group.uuid
        let uid = member.userID
        if !gid.isEmpty, !uid.isEmpty {
            Task { @MainActor in
                if await Backend.shared.transferOwnership(groupID: gid, newOwnerUserID: uid) {
                    applyLocalTransfer(to: member)
                    await GroupSync.pull(context: context)
                }
            }
        } else {
            applyLocalTransfer(to: member)
        }
    }

    private func applyLocalTransfer(to member: GroupMember) {
        if let currentOwner = group.members.first(where: { $0.role == .owner }) {
            currentOwner.role = .organizer
            currentOwner.needsPush = false
        }
        member.role = .owner
        member.needsPush = false
    }

    private func gradeBinding(_ member: GroupMember) -> Binding<String> {
        Binding(get: { member.grade }, set: {
            member.grade = $0
            dirtyGrades.insert(member.persistentModelID)
        })
    }

    private func commitGrade(_ member: GroupMember) {
        dirtyGrades.remove(member.persistentModelID)
        let gid = group.uuid, uid = member.userID, g = member.grade
        guard !gid.isEmpty, !uid.isEmpty else { return }
        Task { @MainActor in _ = await Backend.shared.setMemberGrade(groupID: gid, memberUserID: uid, grade: g) }
    }

    private func flushGrades() {
        let gid = group.uuid
        guard !gid.isEmpty else { dirtyGrades.removeAll(); return }
        for member in group.members where dirtyGrades.contains(member.persistentModelID) && !member.userID.isEmpty {
            let uid = member.userID, g = member.grade
            Task { @MainActor in _ = await Backend.shared.setMemberGrade(groupID: gid, memberUserID: uid, grade: g) }
        }
        dirtyGrades.removeAll()
    }

    private func gradeAll() {
        let g = bulkGrade.trimmingCharacters(in: .whitespaces)
        for member in group.members where member.role == .member && !member.userID.isEmpty { member.grade = g }
        bulkGrade = ""
        let gid = group.uuid
        guard !gid.isEmpty else { return }
        Task { @MainActor in _ = await Backend.shared.setAllGrades(groupID: gid, grade: g) }
    }

    private func takeSnapshot() {
        var map: [PersistentIdentifier: MemberRT] = [:]
        for member in group.members {
            map[member.persistentModelID] = MemberRT(role: member.roleRaw, title: member.title, needsPush: member.needsPush)
        }
        snapshot = GroupSnapshot(
            name: group.name, notes: group.notes, meetingInfo: group.meetingInfo,
            pinnedAnnouncement: group.pinnedAnnouncement, colorHex: group.colorHex,
            symbolName: group.symbolName, kindRaw: group.kindRaw,
            requiresApproval: group.requiresApproval, rosterVisible: group.rosterVisible,
            freeBusyShared: group.freeBusyShared, whoCanPostRaw: group.whoCanPostRaw,
            whoCanAddRaw: group.whoCanAddRaw, commonGoal: group.commonGoal,
            memberRoleTitle: map
        )
    }

    private func cancel() {
        if let snapshot {
            group.name = snapshot.name
            group.notes = snapshot.notes
            group.meetingInfo = snapshot.meetingInfo
            group.pinnedAnnouncement = snapshot.pinnedAnnouncement
            group.colorHex = snapshot.colorHex
            group.symbolName = snapshot.symbolName
            group.kindRaw = snapshot.kindRaw
            group.requiresApproval = snapshot.requiresApproval
            group.rosterVisible = snapshot.rosterVisible
            group.freeBusyShared = snapshot.freeBusyShared
            group.whoCanPostRaw = snapshot.whoCanPostRaw
            group.whoCanAddRaw = snapshot.whoCanAddRaw
            group.commonGoal = snapshot.commonGoal
            for member in group.members {
                if let rt = snapshot.memberRoleTitle[member.persistentModelID] {
                    member.roleRaw = rt.role
                    member.title = rt.title
                    member.needsPush = rt.needsPush
                }
            }
        }
        dismiss()
    }
}

private struct MemberRT {
    var role: String
    var title: String
    var needsPush: Bool
}

private struct GroupSnapshot {
    var name: String
    var notes: String
    var meetingInfo: String
    var pinnedAnnouncement: String
    var colorHex: String
    var symbolName: String
    var kindRaw: String
    var requiresApproval: Bool
    var rosterVisible: Bool
    var freeBusyShared: Bool
    var whoCanPostRaw: String
    var whoCanAddRaw: String
    var commonGoal: String
    var memberRoleTitle: [PersistentIdentifier: MemberRT]
}
