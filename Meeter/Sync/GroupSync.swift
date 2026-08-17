import Foundation
import SwiftData

@MainActor
enum GroupSync {
    static func push(context: ModelContext) async {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        guard Backend.shared.isConfigured else { Backend.shared.note("Not connected to Supabase (no keys)."); return }
        guard let myEmail = Backend.shared.signedInEmail?.lowercased(),
              let uid = Backend.shared.currentUserID else { Backend.shared.note("Sign in to sync your groups."); return }

        let settings = (try? context.fetch(FetchDescriptor<AppSettings>()))?.first
        if let settings, settings.userEmail.isEmpty {
            settings.userEmail = myEmail
        }
        backfillAuthorship(email: myEmail, context: context)

        let trimmedName = (settings?.greetingName ?? "").trimmingCharacters(in: .whitespaces)
        let myName = trimmedName.isEmpty ? String(myEmail.prefix(while: { $0 != "@" })) : trimmedName
        await Backend.shared.syncProfileName(email: myEmail, name: myName)

        if let settings, !settings.pendingDeletions.isEmpty {
            let done = await Backend.shared.deleteRows(settings.pendingDeletions)
            if !done.isEmpty {
                settings.pendingDeletions.removeAll { done.contains($0) }
                try? context.save()
            }
        }

        let allGroups = (try? context.fetch(FetchDescriptor<MeetGroup>())) ?? []
        let myGroups = allGroups.filter { group in
            group.members.contains { $0.email.lowercased() == myEmail }
        }
        guard !myGroups.isEmpty else { Backend.shared.note("No groups to sync yet."); return }

        var groupDTOs: [GroupDTO] = []
        var memberDTOs: [MemberDTO] = []
        var inviteDTOs: [InviteDTO] = []
        var messageDTOs: [MessageDTO] = []
        var eventDTOs: [EventDTO] = []
        var reminderDTOs: [GroupReminderDTO] = []
        var pushedEditedMembers: [GroupMember] = []

        for group in myGroups {
            if let mine = group.members.first(where: { $0.email.lowercased() == myEmail }),
               !mine.userID.isEmpty, mine.userID.lowercased() != uid.lowercased() { continue }
            let iOwn = group.members.contains { $0.role == .owner && $0.email.lowercased() == myEmail }
            let isServerGroup = !group.uuid.isEmpty && group.members.contains { $0.role == .owner }
            guard iOwn || isServerGroup else { continue }

            assignID(group)
            if iOwn {
                groupDTOs.append(GroupDTO(id: group.uuid, owner_id: uid, name: group.name,
                                          color_hex: group.colorHex, symbol_name: group.symbolName,
                                          join_code: group.joinCode, notes: group.notes,
                                          kind: group.kindRaw, meeting_info: group.meetingInfo,
                                          pinned_announcement: group.pinnedAnnouncement,
                                          requires_approval: group.requiresApproval, roster_visible: group.rosterVisible,
                                          free_busy_shared: group.freeBusyShared,
                                          who_can_post: group.whoCanPostRaw, who_can_add: group.whoCanAddRaw))
                for invite in group.invites {
                    assignID(invite)
                    inviteDTOs.append(InviteDTO(id: invite.uuid, group_id: group.uuid, email: invite.email))
                }
                for member in group.members where member.needsPush && !member.userID.isEmpty && member.email.lowercased() != myEmail {
                    if await Backend.shared.updateMember(groupID: group.uuid, memberUserID: member.userID,
                                                         role: member.role.rawValue, title: member.title, quiet: true) {
                        member.needsPush = false
                    }
                }
            }
            for event in group.events where !event.serverConfirmed && (iOwn || event.createdByEmail.lowercased() == myEmail) {
                assignID(event)
                eventDTOs.append(EventDTO(id: event.uuid, group_id: group.uuid, title: event.title, date: event.date))
            }
            if let me = group.members.first(where: { $0.email.lowercased() == myEmail }) {
                assignID(me)
                if me.name != myName { me.name = myName }
                if me.serverConfirmed {
                    if await Backend.shared.updateMyMember(groupID: group.uuid,
                                                           title: me.title, displayName: me.name, email: me.email,
                                                           didShareSchedule: me.didShareSchedule, freeMask: me.freeMask) {
                        me.needsPush = false
                    }
                } else if iOwn && !group.serverConfirmed {
                    memberDTOs.append(MemberDTO(id: me.uuid, group_id: group.uuid, user_id: uid,
                                                role: me.role.rawValue, title: me.title,
                                                display_name: me.name, email: me.email,
                                                did_share_schedule: me.didShareSchedule,
                                                free_mask: me.freeMask))
                    if me.needsPush { pushedEditedMembers.append(me) }
                }
            }
            for message in group.messages where !message.serverConfirmed && (iOwn || message.senderEmail.lowercased() == myEmail) {
                assignID(message)
                messageDTOs.append(MessageDTO(id: message.uuid, group_id: group.uuid, sender_id: uid,
                                              sender_name: message.senderName,
                                              sender_email: message.senderEmail.isEmpty ? myEmail : message.senderEmail,
                                              text: message.text,
                                              is_deleted: message.isDeleted))
            }
            for reminder in group.reminders where !reminder.serverConfirmed && (iOwn || reminder.createdByEmail.lowercased() == myEmail) {
                assignID(reminder)
                reminderDTOs.append(GroupReminderDTO(id: reminder.uuid, group_id: group.uuid, creator_id: uid,
                                                     title: reminder.title, notes: reminder.notes,
                                                     due_date: reminder.dueDate, is_assignment: reminder.isAssignment,
                                                     created_by_name: reminder.createdByName,
                                                     created_by_email: reminder.createdByEmail))
            }
        }
        try? context.save()

        if groupDTOs.isEmpty && memberDTOs.isEmpty && inviteDTOs.isEmpty
            && messageDTOs.isEmpty && eventDTOs.isEmpty && reminderDTOs.isEmpty { return }

        let ok = await Backend.shared.pushGroups(groups: groupDTOs, members: memberDTOs, invites: inviteDTOs,
                                                 messages: messageDTOs, events: eventDTOs, reminders: reminderDTOs)
        if ok {
            for member in pushedEditedMembers { member.needsPush = false }
            try? context.save()
        }
    }

    static func pull(context: ModelContext) async {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        guard Backend.shared.isConfigured, Backend.shared.signedInEmail != nil else { return }
        await Backend.shared.refreshInvites()
        guard let pulled = await Backend.shared.pullGroups() else { return }
        let gradeMap = Dictionary(await Backend.shared.fetchGrades().compactMap { row -> (String, String)? in
            guard let uid = row.user_id, !uid.isEmpty else { return nil }
            return ("\(row.group_id.lowercased())|\(uid.lowercased())", row.grade)
        }, uniquingKeysWith: { _, last in last })
        merge(pulled, gradeMap: gradeMap, into: context)
        GroupReminderInbox.materialize(context: context)
    }

    private static func merge(_ pulled: [GroupPullDTO], gradeMap: [String: String], into context: ModelContext) {
        let localGroups = (try? context.fetch(FetchDescriptor<MeetGroup>())) ?? []
        var byUUID: [String: MeetGroup] = [:]
        for existing in localGroups where !existing.uuid.isEmpty { byUUID[existing.uuid] = existing }
        let myUID = Backend.shared.currentUserID?.lowercased() ?? ""
        let myEmail = Backend.shared.signedInEmail?.lowercased() ?? ""

        let pulledGroupIDs = Set(pulled.map { $0.id })
        for group in localGroups where !group.uuid.isEmpty && !pulledGroupIDs.contains(group.uuid) {
            guard !myEmail.isEmpty,
                  let myRow = group.members.first(where: { $0.email.lowercased() == myEmail }) else { continue }
            guard group.serverConfirmed || !myRow.userID.isEmpty else { continue }
            for reminder in group.reminders where !reminder.uuid.isEmpty {
                let uuid = reminder.uuid
                let descriptor = FetchDescriptor<ReminderItem>(predicate: #Predicate { $0.sourceGroupReminderUUID == uuid })
                if let copies = try? context.fetch(descriptor) { for copy in copies { context.delete(copy) } }
            }
            context.delete(group)
        }

        for dto in pulled {
            let existed = byUUID[dto.id] != nil
            let group: MeetGroup
            if let existing = byUUID[dto.id] {
                group = existing
            } else {
                group = MeetGroup(name: dto.name, colorHex: dto.color_hex, symbolName: dto.symbol_name,
                                  joinCode: dto.join_code, notes: dto.notes)
                group.uuid = dto.id
                context.insert(group)
                byUUID[dto.id] = group
            }
            group.name = dto.name
            group.colorHex = dto.color_hex
            group.symbolName = dto.symbol_name
            group.joinCode = dto.join_code
            group.notes = dto.notes
            group.kindRaw = dto.kind
            group.meetingInfo = dto.meeting_info
            group.pinnedAnnouncement = dto.pinned_announcement
            group.requiresApproval = dto.requires_approval
            group.rosterVisible = dto.roster_visible
            group.freeBusyShared = dto.free_busy_shared
            group.whoCanPostRaw = dto.who_can_post
            group.whoCanAddRaw = dto.who_can_add
            group.serverConfirmed = true

            let pulledMemberIDs = Set(dto.group_members.map { $0.id })
            for m in dto.group_members {
                if let existing = group.members.first(where: { $0.uuid == m.id }) {
                    if !m.display_name.isEmpty && m.email.lowercased() != myEmail { existing.name = m.display_name }
                    existing.email = m.email
                    let isMine = m.email.lowercased() == myEmail || (!myUID.isEmpty && m.user_id?.lowercased() == myUID)
                    if isMine {
                        existing.role = GroupRole(rawValue: m.role) ?? .member
                        if !existing.needsPush { existing.title = m.title }
                    } else if !existing.needsPush {
                        existing.title = m.title
                        existing.role = GroupRole(rawValue: m.role) ?? .member
                    }
                    if existing.email.lowercased() != myEmail {
                        existing.didShareSchedule = m.did_share_schedule
                        existing.freeMask = m.free_mask
                    }
                    if let uid = m.user_id { existing.userID = uid }
                    existing.serverConfirmed = true
                } else {
                    let member = GroupMember(name: m.display_name.isEmpty ? m.email : m.display_name,
                                             role: GroupRole(rawValue: m.role) ?? .member,
                                             email: m.email, group: group)
                    member.uuid = m.id
                    member.userID = m.user_id ?? ""
                    member.title = m.title
                    member.didShareSchedule = m.did_share_schedule
                    member.freeMask = m.free_mask
                    member.serverConfirmed = true
                    context.insert(member)
                    if existed { context.insert(GroupActivity(kind: .joined, summary: "\(member.name) joined", group: group)) }
                }
            }
            for member in group.members where member.serverConfirmed && !member.uuid.isEmpty && !pulledMemberIDs.contains(member.uuid) {
                context.delete(member)
            }
            for member in group.members where !member.userID.isEmpty {
                member.grade = gradeMap["\(group.uuid.lowercased())|\(member.userID.lowercased())"] ?? ""
            }
            let iAmMember = dto.group_members.contains { ($0.user_id?.lowercased() == myUID) && $0.role != "pending" }
            let pulledInviteIDs = Set(dto.group_invites.map { $0.id })
            for invite in dto.group_invites {
                if let existing = group.invites.first(where: { $0.uuid == invite.id }) {
                    existing.serverConfirmed = true
                } else {
                    let local = GroupInvite(email: invite.email, group: group)
                    local.uuid = invite.id
                    local.serverConfirmed = true
                    context.insert(local)
                }
            }
            for invite in group.invites where iAmMember && invite.serverConfirmed && !invite.uuid.isEmpty && !pulledInviteIDs.contains(invite.uuid) {
                context.delete(invite)
            }
            let pulledMessageIDs = Set(dto.group_messages.map { $0.id })
            for message in dto.group_messages {
                let deleted = message.is_deleted ?? false
                if let existing = group.messages.first(where: { $0.uuid == message.id }) {
                    if deleted && !existing.isDeleted {
                        existing.isDeleted = true
                        existing.text = ""
                    }
                    existing.serverConfirmed = true
                } else {
                    let local = GroupMessage(text: deleted ? "" : message.text, senderName: message.sender_name, group: group)
                    local.uuid = message.id
                    local.senderEmail = message.sender_email ?? ""
                    local.isDeleted = deleted
                    local.serverConfirmed = true
                    context.insert(local)
                    if existed && !deleted { context.insert(GroupActivity(kind: .message, summary: "\(message.sender_name): \(message.text)", group: group)) }
                }
            }
            for message in group.messages where iAmMember && message.serverConfirmed && !message.uuid.isEmpty && !pulledMessageIDs.contains(message.uuid) {
                context.delete(message)
            }
            let pulledEventIDs = Set(dto.group_events.map { $0.id })
            for event in dto.group_events {
                if let existing = group.events.first(where: { $0.uuid == event.id }) {
                    existing.serverConfirmed = true
                } else {
                    let local = GroupEvent(title: event.title, date: event.date, group: group)
                    local.uuid = event.id
                    local.serverConfirmed = true
                    context.insert(local)
                    if existed { context.insert(GroupActivity(kind: .meeting, summary: "New meeting · \(event.title)", group: group)) }
                }
            }
            for event in group.events where iAmMember && event.serverConfirmed && !event.uuid.isEmpty && !pulledEventIDs.contains(event.uuid) {
                context.delete(event)
            }
            let pulledReminderIDs = Set(dto.group_reminders.map { $0.id })
            for reminder in dto.group_reminders {
                if let existing = group.reminders.first(where: { $0.uuid == reminder.id }) {
                    existing.serverConfirmed = true
                } else {
                    let local = GroupReminder(title: reminder.title, notes: reminder.notes, dueDate: reminder.due_date,
                                              isAssignment: reminder.is_assignment, createdByName: reminder.created_by_name,
                                              createdByEmail: reminder.created_by_email, group: group)
                    local.uuid = reminder.id
                    local.serverConfirmed = true
                    context.insert(local)
                    if existed { context.insert(GroupActivity(kind: .assignment, summary: "New assignment · \(reminder.title)", group: group)) }
                }
            }
            for reminder in group.reminders where iAmMember && reminder.serverConfirmed && !reminder.uuid.isEmpty && !pulledReminderIDs.contains(reminder.uuid) {
                let uuid = reminder.uuid
                let descriptor = FetchDescriptor<ReminderItem>(predicate: #Predicate { $0.sourceGroupReminderUUID == uuid })
                if let copies = try? context.fetch(descriptor) { for copy in copies { context.delete(copy) } }
                context.delete(reminder)
            }
            GroupActivityLog.prune(group, context: context)
        }
        try? context.save()
    }

    static func resetLocalGroups(context: ModelContext) {
        try? context.delete(model: GroupActivity.self)
        try? context.delete(model: GroupMessage.self)
        try? context.delete(model: GroupReminder.self)
        try? context.delete(model: GroupEvent.self)
        try? context.delete(model: GroupInvite.self)
        try? context.delete(model: GroupMember.self)
        try? context.delete(model: MeetGroup.self)
        let materialized = (try? context.fetch(FetchDescriptor<ReminderItem>())) ?? []
        for reminder in materialized where !reminder.sourceGroupReminderUUID.isEmpty { context.delete(reminder) }
        if let settings = (try? context.fetch(FetchDescriptor<AppSettings>()))?.first {
            settings.pendingDeletions.removeAll()
        }
        try? context.save()
    }

    static func backfillAuthorship(email: String, context: ModelContext) {
        let clean = email.lowercased()
        guard !clean.isEmpty else { return }
        let groups = (try? context.fetch(FetchDescriptor<MeetGroup>())) ?? []
        var changed = false
        for group in groups where group.uuid.isEmpty {
            for member in group.members where member.email.isEmpty { member.email = clean; changed = true }
            for message in group.messages where message.senderEmail.isEmpty { message.senderEmail = clean; changed = true }
            for reminder in group.reminders where reminder.createdByEmail.isEmpty { reminder.createdByEmail = clean; changed = true }
            for event in group.events where event.createdByEmail.isEmpty { event.createdByEmail = clean; changed = true }
        }
        if changed { try? context.save() }
    }

    private static func newID() -> String { UUID().uuidString.lowercased() }
    private static func assignID(_ group: MeetGroup) { if group.uuid.isEmpty { group.uuid = newID() } }
    private static func assignID(_ member: GroupMember) { if member.uuid.isEmpty { member.uuid = newID() } }
    private static func assignID(_ invite: GroupInvite) { if invite.uuid.isEmpty { invite.uuid = newID() } }
    private static func assignID(_ message: GroupMessage) { if message.uuid.isEmpty { message.uuid = newID() } }
    private static func assignID(_ event: GroupEvent) { if event.uuid.isEmpty { event.uuid = newID() } }
    private static func assignID(_ reminder: GroupReminder) { if reminder.uuid.isEmpty { reminder.uuid = newID() } }
}
