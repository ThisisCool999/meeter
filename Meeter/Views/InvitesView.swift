import SwiftUI
import SwiftData

struct InvitesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]
    @Query private var groups: [MeetGroup]

    let palette: Palette

    @State private var busyID: String?
    @State private var loading = true
    @State private var note: String?

    private var settings: AppSettings? { settingsList.first }
    private var myEmail: String { (Backend.shared.signedInEmail ?? settings?.userEmail ?? "").lowercased() }
    private var myName: String {
        let greeting = settings?.greetingName ?? ""
        return greeting.isEmpty ? String(myEmail.prefix(while: { $0 != "@" })) : greeting
    }
    private var joinedGroupUUIDs: Set<String> {
        Set(groups
            .filter { group in group.members.contains { $0.email.lowercased() == myEmail } }
            .map { $0.uuid }
            .filter { !$0.isEmpty })
    }
    private var invites: [InviteInfoDTO] {
        Backend.shared.pendingInvites.filter { !joinedGroupUUIDs.contains($0.group_id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Group invites").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let note {
                        Text(note)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    if loading && invites.isEmpty {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Checking for invites…")
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundStyle(palette.textSecondary)
                        }
                        .padding(.vertical, 8)
                    } else if invites.isEmpty {
                        emptyState
                    } else {
                        ForEach(invites) { invite in
                            inviteCard(invite)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack {
                Button { Task { await reload() } } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                Spacer()
                Button("Done", action: dismiss.callAsFunction)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 460, height: 520)
        .background(palette.background)
        .task { await reload() }
    }

    private var emptyState: some View {
        CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "envelope.open")
                    .font(.title2)
                    .foregroundStyle(palette.primary)
                    .accessibilityHidden(true)
                Text("No invites right now")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Text("When someone invites \(myEmail.isEmpty ? "your email" : myEmail) to a group, it shows up here for you to accept. You can also join instantly with a code.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private func inviteCard(_ invite: InviteInfoDTO) -> some View {
        CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: invite.symbol_name)
                        .font(.title2)
                        .foregroundStyle(Color(hex: invite.color_hex))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(invite.name)
                            .font(.system(.body, design: .rounded).weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text("You've been invited to join")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer()
                }
                HStack(spacing: 10) {
                    Button { Task { await accept(invite) } } label: {
                        Label("Accept", systemImage: "checkmark")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(busyID != nil)
                    Button(role: .destructive) { Task { await decline(invite) } } label: {
                        Label("Decline", systemImage: "xmark")
                    }
                    .buttonStyle(.bordered)
                    .tint(palette.danger)
                    .disabled(busyID != nil)
                    if busyID == invite.group_id {
                        ProgressView().controlSize(.small)
                    }
                }
            }
        }
    }

    private func reload() async {
        loading = true
        await Backend.shared.refreshInvites()
        loading = false
    }

    private func accept(_ invite: InviteInfoDTO) async {
        busyID = invite.group_id
        if let role = await Backend.shared.acceptInvite(invite, displayName: myName, email: myEmail) {
            await GroupSync.pull(context: context)
            note = role == "pending"
                ? "Request sent — \(invite.name) unlocks once the owner approves you. It's in your sidebar marked “request sent”."
                : "Joined \(invite.name) — find it in your sidebar."
        } else {
            note = Backend.shared.syncStatus
        }
        busyID = nil
    }

    private func decline(_ invite: InviteInfoDTO) async {
        busyID = invite.group_id
        await Backend.shared.declineInvite(groupID: invite.group_id, email: myEmail)
        busyID = nil
    }
}
