import Foundation
import Observation

struct GroupDTO: Codable, Sendable {
    var id: String
    var owner_id: String?
    var name: String
    var color_hex: String
    var symbol_name: String
    var join_code: String
    var notes: String
    var kind: String
    var meeting_info: String
    var pinned_announcement: String
    var requires_approval: Bool
    var roster_visible: Bool
    var free_busy_shared: Bool
    var who_can_post: String
    var who_can_add: String
}

struct MemberDTO: Codable, Sendable {
    var id: String
    var group_id: String
    var user_id: String?
    var role: String
    var title: String
    var display_name: String
    var email: String
    var did_share_schedule: Bool
    var free_mask: Int
}

struct InviteDTO: Codable, Sendable {
    var id: String
    var group_id: String
    var email: String
}

struct MessageDTO: Codable, Sendable {
    var id: String
    var group_id: String
    var sender_id: String?
    var sender_name: String
    var sender_email: String
    var text: String
    var is_deleted: Bool
}

struct EventDTO: Codable, Sendable {
    var id: String
    var group_id: String
    var title: String
    var date: Date
}

struct GroupReminderDTO: Codable, Sendable {
    var id: String
    var group_id: String
    var creator_id: String?
    var title: String
    var notes: String
    var due_date: Date?
    var is_assignment: Bool
    var created_by_name: String
    var created_by_email: String
}

struct JoinResultDTO: Codable, Sendable {
    var group_id: String?
    var role: String?
}

struct InviteInfoDTO: Codable, Sendable, Identifiable {
    var group_id: String
    var name: String
    var color_hex: String
    var symbol_name: String
    var join_code: String
    var kind: String
    var id: String { group_id }
}

struct MemberPullDTO: Codable, Sendable {
    var id: String
    var user_id: String?
    var role: String
    var title: String
    var display_name: String
    var email: String
    var did_share_schedule: Bool
    var free_mask: Int
}

struct InvitePullDTO: Codable, Sendable {
    var id: String
    var email: String
}

struct MessagePullDTO: Codable, Sendable {
    var id: String
    var sender_name: String
    var sender_email: String?
    var text: String
    var is_deleted: Bool?
}

struct EventPullDTO: Codable, Sendable {
    var id: String
    var title: String
    var date: Date
}

struct GroupReminderPullDTO: Codable, Sendable {
    var id: String
    var title: String
    var notes: String
    var due_date: Date?
    var is_assignment: Bool
    var created_by_name: String
    var created_by_email: String
}

struct GradeRowDTO: Codable, Sendable {
    var group_id: String
    var user_id: String?
    var grade: String
}

struct GroupPullDTO: Codable, Sendable {
    var id: String
    var name: String
    var color_hex: String
    var symbol_name: String
    var join_code: String
    var notes: String
    var kind: String
    var meeting_info: String
    var pinned_announcement: String
    var requires_approval: Bool
    var roster_visible: Bool
    var free_busy_shared: Bool
    var who_can_post: String
    var who_can_add: String
    var group_members: [MemberPullDTO]
    var group_invites: [InvitePullDTO]
    var group_messages: [MessagePullDTO]
    var group_events: [EventPullDTO]
    var group_reminders: [GroupReminderPullDTO]
}

protocol SyncService {
    var isSignedIn: Bool { get }
    var currentEmail: String? { get }
    var currentUserID: String? { get }
    func signIn(email: String, password: String) async throws
    func signUp(email: String, password: String) async throws
    func sendRecoveryCode(email: String) async throws
    func resetPassword(email: String, code: String, newPassword: String) async throws
    func signOut() async
    func deleteAccount() async throws
    func syncProfile(email: String, displayName: String) async throws
    func pushGroups(groups: [GroupDTO], members: [MemberDTO], invites: [InviteDTO], messages: [MessageDTO], events: [EventDTO], reminders: [GroupReminderDTO]) async throws
    func pullGroups() async throws -> [GroupPullDTO]
    func fetchGrades() async throws -> [GradeRowDTO]
    func fetchInvites() async throws -> [InviteInfoDTO]
    func acceptInvite(groupID: String, joinCode: String, displayName: String, email: String) async throws -> String
    func declineInvite(groupID: String, email: String) async throws
    func approveMember(groupID: String, memberUserID: String) async throws
    func transferOwnership(groupID: String, newOwnerUserID: String) async throws
    func updateMember(groupID: String, memberUserID: String, role: String, title: String) async throws
    func updateMyMember(groupID: String, title: String, displayName: String, email: String, didShareSchedule: Bool, freeMask: Int) async throws
    func setMemberGrade(groupID: String, memberUserID: String, grade: String) async throws
    func setAllGrades(groupID: String, grade: String) async throws
    func markMessageDeleted(uuid: String) async throws
    func deleteRow(table: String, uuid: String) async throws
    func joinByCode(_ code: String) async throws -> String?
}

final class LocalOnlySyncService: SyncService {
    var isSignedIn: Bool { false }
    var currentEmail: String? { nil }
    var currentUserID: String? { nil }
    func signIn(email: String, password: String) async throws {}
    func signUp(email: String, password: String) async throws {}
    func sendRecoveryCode(email: String) async throws {}
    func resetPassword(email: String, code: String, newPassword: String) async throws {}
    func signOut() async {}
    func deleteAccount() async throws {}
    func syncProfile(email: String, displayName: String) async throws {}
    func pushGroups(groups: [GroupDTO], members: [MemberDTO], invites: [InviteDTO], messages: [MessageDTO], events: [EventDTO], reminders: [GroupReminderDTO]) async throws {}
    func pullGroups() async throws -> [GroupPullDTO] { [] }
    func fetchGrades() async throws -> [GradeRowDTO] { [] }
    func fetchInvites() async throws -> [InviteInfoDTO] { [] }
    func acceptInvite(groupID: String, joinCode: String, displayName: String, email: String) async throws -> String { "member" }
    func declineInvite(groupID: String, email: String) async throws {}
    func approveMember(groupID: String, memberUserID: String) async throws {}
    func transferOwnership(groupID: String, newOwnerUserID: String) async throws {}
    func updateMember(groupID: String, memberUserID: String, role: String, title: String) async throws {}
    func updateMyMember(groupID: String, title: String, displayName: String, email: String, didShareSchedule: Bool, freeMask: Int) async throws {}
    func setMemberGrade(groupID: String, memberUserID: String, grade: String) async throws {}
    func setAllGrades(groupID: String, grade: String) async throws {}
    func markMessageDeleted(uuid: String) async throws {}
    func deleteRow(table: String, uuid: String) async throws {}
    func joinByCode(_ code: String) async throws -> String? { nil }
}

struct SupabaseConfig {
    let url: URL
    let anonKey: String

    static func load(_ bundle: Bundle = .main) -> SupabaseConfig? {
        guard let plistURL = bundle.url(forResource: "Supabase", withExtension: "plist"),
              let dict = NSDictionary(contentsOf: plistURL),
              let ref = dict["SupabaseRef"] as? String, !ref.isEmpty,
              let anonKey = dict["SupabaseAnonKey"] as? String, !anonKey.isEmpty,
              let url = URL(string: "https://\(ref).supabase.co") else { return nil }
        return SupabaseConfig(url: url, anonKey: anonKey)
    }
}

enum SyncServiceFactory {
    static func make() -> SyncService {
        #if canImport(Supabase)
        if let config = SupabaseConfig.load() {
            return SupabaseSyncService(url: config.url, anonKey: config.anonKey)
        }
        #endif
        return LocalOnlySyncService()
    }

    static var isConfigured: Bool {
        #if canImport(Supabase)
        return SupabaseConfig.load() != nil
        #else
        return false
        #endif
    }
}

@MainActor
@Observable
final class Backend {
    static let shared = Backend()

    private let service: SyncService
    private(set) var signedInEmail: String?
    private(set) var syncStatus: String = ""
    private(set) var pendingInvites: [InviteInfoDTO] = []

    func note(_ message: String) { syncStatus = message }

    private init() {
        service = SyncServiceFactory.make()
        signedInEmail = service.currentEmail
    }

    var isConfigured: Bool { SyncServiceFactory.isConfigured }
    var currentUserID: String? { service.currentUserID }

    static let offlineMessage = "No internet connection. Connect to Wi-Fi and try again — your sign-in needs the network."

    func isConnectionError(_ error: Error) -> Bool {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost,
                 .cannotFindHost, .dnsLookupFailed, .timedOut, .secureConnectionFailed,
                 .dataNotAllowed, .internationalRoamingOff:
                return true
            default: break
            }
        }
        let t = error.localizedDescription.lowercased()
        return t.contains("offline") || t.contains("internet connection")
            || t.contains("secure connection") || t.contains("network connection")
            || t.contains("could not connect") || t.contains("timed out")
            || t.contains("connection appears") || t.contains("connect to the server")
    }

    func authenticate(email: String, password: String) async -> String? {
        do {
            try await service.signIn(email: email, password: password)
            if service.isSignedIn { return await finishSignIn(email) }
        } catch {
            if isConnectionError(error) { return Backend.offlineMessage }
            if error.localizedDescription.lowercased().contains("confirm") {
                return "Confirm your email first — open the link we sent to \(email), then sign in."
            }
        }
        do {
            try await service.signUp(email: email, password: password)
        } catch {
            if isConnectionError(error) { return Backend.offlineMessage }
            let text = error.localizedDescription.lowercased()
            if text.contains("rate") || text.contains("too many") || (text.contains("email") && text.contains("limit")) {
                return "Too many emails for now — the confirmation email is rate-limited. Wait a while and try again, and check your spam folder. (Set up custom email in Supabase to lift this limit.)"
            }
            if text.contains("registered") || text.contains("exists") || text.contains("already") {
                return "That email already has an account — check your password."
            }
            return "Couldn't sign in: \(error.localizedDescription)"
        }
        if service.isSignedIn { return await finishSignIn(email) }
        return "Account created — open the confirmation link we emailed to \(email). It may open a blank \"localhost\" page that won't load — that's fine, your email is already confirmed. Then come back and press Continue."
    }

    func sendPasswordReset(email: String) async -> String? {
        do {
            try await service.sendRecoveryCode(email: email)
            return nil
        } catch {
            if isConnectionError(error) { return Backend.offlineMessage }
            return "Couldn't send the code: \(error.localizedDescription)"
        }
    }

    func completePasswordReset(email: String, code: String, newPassword: String) async -> String? {
        do {
            try await service.resetPassword(email: email, code: code, newPassword: newPassword)
            if service.isSignedIn { return await finishSignIn(email) }
            return "That code didn't work — double-check it, or send a new one."
        } catch {
            let t = error.localizedDescription.lowercased()
            let passwordProblem = t.contains("password") || t.contains("at least") || t.contains("weak") || t.contains("short") || t.contains("characters")
            if service.isSignedIn {
                _ = await finishSignIn(email)
                return passwordProblem
                    ? "Code accepted, but that password was too weak — you're signed in; set a stronger one from Account."
                    : "Code accepted, but the new password didn't save — you're signed in; set it from Account."
            }
            if isConnectionError(error) { return Backend.offlineMessage }
            if passwordProblem { return "Pick a stronger password — your account needs a longer one." }
            if t.contains("expired") || t.contains("invalid") || t.contains("token") || t.contains("otp") {
                return "That code didn't work — double-check it, or send a new one."
            }
            return "Couldn't reset your password: \(error.localizedDescription)"
        }
    }

    private func finishSignIn(_ email: String) async -> String? {
        let resolved = service.currentEmail ?? email
        signedInEmail = resolved
        try? await service.syncProfile(email: resolved, displayName: "")
        return nil
    }

    private var lastSyncedProfileName: String?

    func syncProfileName(email: String, name: String) async {
        guard signedInEmail != nil, !name.isEmpty, name != lastSyncedProfileName else { return }
        do {
            try await service.syncProfile(email: email, displayName: name)
            lastSyncedProfileName = name
        } catch { }
    }

    @discardableResult
    func pushGroups(groups: [GroupDTO], members: [MemberDTO], invites: [InviteDTO], messages: [MessageDTO], events: [EventDTO], reminders: [GroupReminderDTO]) async -> Bool {
        do {
            try await service.pushGroups(groups: groups, members: members, invites: invites, messages: messages, events: events, reminders: reminders)
            syncStatus = "Uploaded \(groups.count) group\(groups.count == 1 ? "" : "s") just now."
            return true
        } catch {
            syncStatus = isConnectionError(error) ? Backend.offlineMessage : "Upload failed: \(error.localizedDescription) — try Settings ▸ Troubleshooting ▸ Fix groups sync."
            return false
        }
    }

    func pullGroups() async -> [GroupPullDTO]? {
        do {
            return try await service.pullGroups()
        } catch {
            syncStatus = isConnectionError(error) ? Backend.offlineMessage : "Download failed: \(error.localizedDescription)"
            return nil
        }
    }

    func fetchGrades() async -> [GradeRowDTO] {
        (try? await service.fetchGrades()) ?? []
    }

    func refreshInvites() async {
        guard isConfigured, signedInEmail != nil else { pendingInvites = []; return }
        pendingInvites = (try? await service.fetchInvites()) ?? []
    }

    func acceptInvite(_ info: InviteInfoDTO, displayName: String, email: String) async -> String? {
        do {
            let role = try await service.acceptInvite(groupID: info.group_id, joinCode: info.join_code, displayName: displayName, email: email)
            pendingInvites.removeAll { $0.group_id == info.group_id }
            return role
        } catch {
            syncStatus = "Couldn't accept: \(error.localizedDescription)"
            return nil
        }
    }

    func declineInvite(groupID: String, email: String) async {
        do {
            try await service.declineInvite(groupID: groupID, email: email)
            pendingInvites.removeAll { $0.group_id == groupID }
        } catch {
            syncStatus = "Couldn't decline: \(error.localizedDescription)"
        }
    }

    func approveMember(groupID: String, memberUserID: String) async -> Bool {
        do { try await service.approveMember(groupID: groupID, memberUserID: memberUserID); return true }
        catch { syncStatus = "Couldn't approve: \(error.localizedDescription)"; return false }
    }

    func transferOwnership(groupID: String, newOwnerUserID: String) async -> Bool {
        do { try await service.transferOwnership(groupID: groupID, newOwnerUserID: newOwnerUserID); return true }
        catch { syncStatus = "Couldn't transfer ownership: \(error.localizedDescription)"; return false }
    }

    func updateMember(groupID: String, memberUserID: String, role: String, title: String, quiet: Bool = false) async -> Bool {
        do {
            try await service.updateMember(groupID: groupID, memberUserID: memberUserID, role: role, title: title)
            return true
        } catch {
            if !quiet { syncStatus = "Couldn't change the role: \(error.localizedDescription)" }
            return false
        }
    }

    @discardableResult
    func setMemberGrade(groupID: String, memberUserID: String, grade: String) async -> Bool {
        do {
            try await service.setMemberGrade(groupID: groupID, memberUserID: memberUserID, grade: grade)
            return true
        } catch {
            syncStatus = "Couldn't save the grade: \(error.localizedDescription)"
            return false
        }
    }

    @discardableResult
    func setAllGrades(groupID: String, grade: String) async -> Bool {
        do {
            try await service.setAllGrades(groupID: groupID, grade: grade)
            return true
        } catch {
            syncStatus = "Couldn't save grades: \(error.localizedDescription)"
            return false
        }
    }

    @discardableResult
    func updateMyMember(groupID: String, title: String, displayName: String, email: String, didShareSchedule: Bool, freeMask: Int) async -> Bool {
        do {
            try await service.updateMyMember(groupID: groupID, title: title, displayName: displayName,
                                             email: email, didShareSchedule: didShareSchedule, freeMask: freeMask)
            return true
        } catch {
            syncStatus = "Sync issue (members): \(error.localizedDescription)"
            return false
        }
    }

    func markMessageDeleted(uuid: String) async {
        do { try await service.markMessageDeleted(uuid: uuid) }
        catch { syncStatus = "Couldn't delete the message: \(error.localizedDescription)" }
    }

    func deleteRows(_ tombstones: [String]) async -> [String] {
        var done: [String] = []
        for tombstone in tombstones {
            let parts = tombstone.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { done.append(tombstone); continue }
            do { try await service.deleteRow(table: parts[0], uuid: parts[1]); done.append(tombstone) }
            catch { }
        }
        return done
    }

    func joinByCode(_ code: String) async -> String? {
        do { return try await service.joinByCode(code) }
        catch { syncStatus = "Couldn't join: \(error.localizedDescription)"; return nil }
    }

    func signOut() async {
        await service.signOut()
        signedInEmail = nil
        pendingInvites = []
        lastSyncedProfileName = nil
        syncStatus = ""
    }

    func deleteAccount() async -> Bool {
        do {
            try await service.deleteAccount()
            signedInEmail = nil
            pendingInvites = []
            lastSyncedProfileName = nil
            syncStatus = ""
            return true
        } catch {
            syncStatus = "Couldn't delete the account: \(error.localizedDescription)"
            return false
        }
    }
}

#if canImport(Supabase)
import Supabase

private struct ProfileRow: Encodable {
    let user_id: UUID
    let email: String
    let display_name: String
}

final class SupabaseSyncService: SyncService {
    private let client: SupabaseClient

    init(url: URL, anonKey: String) {
        self.client = SupabaseClient(supabaseURL: url, supabaseKey: anonKey)
    }

    var isSignedIn: Bool {
        client.auth.currentSession != nil
    }

    var currentEmail: String? {
        client.auth.currentSession?.user.email
    }

    var currentUserID: String? {
        client.auth.currentSession?.user.id.uuidString.lowercased()
    }

    func signIn(email: String, password: String) async throws {
        try await client.auth.signIn(email: email, password: password)
    }

    func signUp(email: String, password: String) async throws {
        try await client.auth.signUp(email: email, password: password)
    }

    func sendRecoveryCode(email: String) async throws {
        try await client.auth.resetPasswordForEmail(email)
    }

    func resetPassword(email: String, code: String, newPassword: String) async throws {
        try await client.auth.verifyOTP(email: email, token: code, type: .recovery)
        try await client.auth.update(user: UserAttributes(password: newPassword))
    }

    func signOut() async {
        try? await client.auth.signOut()
    }

    func deleteAccount() async throws {
        _ = try await client.rpc("delete_my_account").execute()
        try? await client.auth.signOut()
    }

    func syncProfile(email: String, displayName: String) async throws {
        guard let userID = client.auth.currentSession?.user.id else { return }
        let row = ProfileRow(user_id: userID, email: email, display_name: displayName)
        try await client.from("profiles").upsert(row).execute()
    }

    func pushGroups(groups: [GroupDTO], members: [MemberDTO], invites: [InviteDTO], messages: [MessageDTO], events: [EventDTO], reminders: [GroupReminderDTO]) async throws {
        var errors: [String] = []
        if !groups.isEmpty {
            do { try await client.from("groups").upsert(groups).execute() } catch { errors.append("groups — \(error.localizedDescription)") }
        }
        if !members.isEmpty {
            var memberError: String?
            for member in members {
                do { try await client.from("group_members").upsert(member, onConflict: "group_id,user_id").execute() }
                catch { memberError = error.localizedDescription }
            }
            if let memberError { errors.append("members — \(memberError)") }
        }
        if !invites.isEmpty {
            do { try await client.from("group_invites").upsert(invites, ignoreDuplicates: true).execute() } catch { errors.append("invites — \(error.localizedDescription)") }
        }
        if !messages.isEmpty {
            do { try await client.from("group_messages").upsert(messages, ignoreDuplicates: true).execute() } catch { errors.append("messages — \(error.localizedDescription)") }
        }
        if !events.isEmpty {
            do { try await client.from("group_events").upsert(events, ignoreDuplicates: true).execute() } catch { errors.append("meetings — \(error.localizedDescription)") }
        }
        if !reminders.isEmpty {
            do { try await client.from("group_reminders").upsert(reminders, ignoreDuplicates: true).execute() } catch { errors.append("assignments — \(error.localizedDescription)") }
        }
        if !errors.isEmpty {
            throw NSError(domain: "MeeterSync", code: 1, userInfo: [NSLocalizedDescriptionKey: errors.joined(separator: " | ")])
        }
    }

    func pullGroups() async throws -> [GroupPullDTO] {
        try await client
            .from("groups")
            .select("*, group_members(*), group_invites(*), group_messages(*), group_events(*), group_reminders(*)")
            .execute()
            .value
    }

    func fetchGrades() async throws -> [GradeRowDTO] {
        try await client.from("member_grades").select("group_id,user_id,grade").execute().value
    }

    func fetchInvites() async throws -> [InviteInfoDTO] {
        guard client.auth.currentSession != nil else { return [] }
        return try await client.rpc("my_invites").execute().value
    }

    func acceptInvite(groupID: String, joinCode: String, displayName: String, email: String) async throws -> String {
        let result: JoinResultDTO = try await client.rpc("join_group", params: ["code": joinCode]).execute().value
        guard result.group_id != nil else {
            try? await client.from("group_invites").delete().eq("group_id", value: groupID).eq("email", value: email).execute()
            throw NSError(domain: "MeeterSync", code: 3, userInfo: [NSLocalizedDescriptionKey: "that group no longer exists."])
        }
        if !displayName.isEmpty, let uid = client.auth.currentSession?.user.id.uuidString.lowercased() {
            try? await client.from("group_members")
                .update(["display_name": displayName, "email": email])
                .eq("group_id", value: groupID)
                .eq("user_id", value: uid)
                .execute()
        }
        try? await client.from("group_invites").delete().eq("group_id", value: groupID).eq("email", value: email).execute()
        return result.role ?? "member"
    }

    func declineInvite(groupID: String, email: String) async throws {
        try await client.from("group_invites").delete().eq("group_id", value: groupID).eq("email", value: email).execute()
    }

    func approveMember(groupID: String, memberUserID: String) async throws {
        _ = try await client.rpc("approve_member", params: ["gid": groupID, "member": memberUserID]).execute()
    }

    func transferOwnership(groupID: String, newOwnerUserID: String) async throws {
        _ = try await client.rpc("transfer_ownership", params: ["gid": groupID, "new_owner": newOwnerUserID]).execute()
    }

    private struct MemberEdit: Encodable {
        let role: String
        let title: String
    }

    func updateMember(groupID: String, memberUserID: String, role: String, title: String) async throws {
        try await client.from("group_members")
            .update(MemberEdit(role: role, title: title))
            .eq("group_id", value: groupID)
            .eq("user_id", value: memberUserID)
            .execute()
        let rows: [IDRow] = try await client.from("group_members")
            .select("id")
            .eq("group_id", value: groupID)
            .eq("user_id", value: memberUserID)
            .eq("role", value: role)
            .execute().value
        if rows.isEmpty {
            throw NSError(domain: "MeeterSync", code: 4,
                          userInfo: [NSLocalizedDescriptionKey: "the change didn't reach the server"])
        }
    }

    func setMemberGrade(groupID: String, memberUserID: String, grade: String) async throws {
        _ = try await client.rpc("set_member_grade", params: ["gid": groupID, "member": memberUserID, "grade": grade]).execute()
    }

    func setAllGrades(groupID: String, grade: String) async throws {
        _ = try await client.rpc("set_all_member_grades", params: ["gid": groupID, "grade": grade]).execute()
    }

    private struct MyMemberEdit: Encodable {
        let title: String
        let display_name: String
        let email: String
        let did_share_schedule: Bool
        let free_mask: Int
    }

    func updateMyMember(groupID: String, title: String, displayName: String, email: String, didShareSchedule: Bool, freeMask: Int) async throws {
        guard let uid = client.auth.currentSession?.user.id.uuidString.lowercased() else { return }
        try await client.from("group_members")
            .update(MyMemberEdit(title: title, display_name: displayName, email: email,
                                 did_share_schedule: didShareSchedule, free_mask: freeMask))
            .eq("group_id", value: groupID)
            .eq("user_id", value: uid)
            .execute()
    }

    private struct MessageDeletion: Encodable {
        let is_deleted: Bool
        let text: String
    }

    func markMessageDeleted(uuid: String) async throws {
        try await client.from("group_messages")
            .update(MessageDeletion(is_deleted: true, text: ""))
            .eq("id", value: uuid)
            .execute()
    }

    private struct IDRow: Decodable { let id: String }

    func deleteRow(table: String, uuid: String) async throws {
        try await client.from(table).delete().eq("id", value: uuid).execute()
        let remaining: [IDRow] = try await client.from(table).select("id").eq("id", value: uuid).execute().value
        if !remaining.isEmpty {
            throw NSError(domain: "MeeterSync", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "couldn't delete from \(table) — no permission"])
        }
    }

    func joinByCode(_ code: String) async throws -> String? {
        let result: JoinResultDTO = try await client.rpc("join_group", params: ["code": code]).execute().value
        guard result.group_id != nil else { return nil }
        return result.role ?? "member"
    }
}
#endif
