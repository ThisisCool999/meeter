import SwiftUI
import SwiftData

struct GroupsView: View {
    @Environment(\.palette) private var palette
    @Environment(AppActions.self) private var actions
    @Query(sort: \MeetGroup.createdAt, order: .reverse) private var groups: [MeetGroup]
    @Query private var settingsList: [AppSettings]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                accountBanner
                if groups.isEmpty {
                    emptyState
                } else {
                    ForEach(groups) { group in
                        Button { actions.pendingGroup = group.persistentModelID } label: { groupCard(group) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Groups")
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.textPrimary)
                Text("Clubs, classes, teams, friend groups — organize each one here.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer()
            Button { actions.route = .joinGroup } label: { Label("Join", systemImage: "qrcode.viewfinder") }
                .buttonStyle(.bordered)
                .tint(palette.primary)
            Button { actions.route = .newGroup(nil) } label: { Label("New", systemImage: "plus") }
                .buttonStyle(.borderedProminent)
                .tint(palette.primary)
        }
    }

    private var myEmail: String { settingsList.first?.userEmail ?? "" }

    @ViewBuilder
    private var accountBanner: some View {
        if myEmail.isEmpty {
            CozyCard(palette: palette) {
                HStack(spacing: 12) {
                    Image(systemName: "envelope.badge")
                        .font(.title3)
                        .foregroundStyle(palette.primary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sign in with your email")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text("So your groups know it's you — and, soon, classmates can add you by email.")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                    }
                    Spacer(minLength: 8)
                    Button("Sign in") { actions.route = .signIn }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                }
            }
        } else {
            CozyCard(palette: palette) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 10) {
                        Image(systemName: "person.crop.circle.fill")
                            .foregroundStyle(palette.primary)
                            .accessibilityHidden(true)
                        Text("Signed in as \(myEmail)")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(palette.textSecondary)
                        Spacer()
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

    private var emptyState: some View {
        CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 6) {
                Text("No groups yet.")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text("Create a group for class group work — chat, plan meeting times, and keep track of assignments together. You'll get a join code to share, or join a friend's with theirs.")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private func groupCard(_ group: MeetGroup) -> some View {
        CozyCard(palette: palette) {
            HStack(spacing: 14) {
                Image(systemName: group.symbolName)
                    .font(.title2)
                    .foregroundStyle(Color(hex: group.colorHex))
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(group.name)
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                        if let className = group.commitment?.name {
                            Text(className)
                                .font(.system(.caption2, design: .rounded).weight(.medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color(hex: group.colorHex).opacity(0.18))
                                .clipShape(Capsule())
                                .foregroundStyle(palette.textPrimary)
                        }
                    }
                    Text("\(group.members.count) member\(group.members.count == 1 ? "" : "s") · code \(group.joinCode)")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }
}

struct CreateGroupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]

    let palette: Palette
    var defaultCommitment: Commitment? = nil

    @State private var name = ""
    @State private var colorHex = "5B7C99"
    @State private var symbolName = "person.3.fill"
    @State private var kind: GroupKind = .club
    @State private var details = ""
    @State private var meetingInfo = ""
    @State private var requiresApproval = false
    @State private var rosterVisible = true
    @State private var freeBusyShared = true
    @State private var whoCanPost: GroupRole = .member
    @State private var whoCanAdd: GroupRole = .organizer

    private let symbols = ["person.3.fill", "book.closed", "sportscourt", "music.note", "theatermasks", "flask", "globe.americas", "gamecontroller", "paintpalette", "leaf"]

    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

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
                Text("New group").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("Basics") {
                    MacTextField(placeholder: "e.g. Chess Club", text: $name, focusOnAppear: true)
                    Picker("Type", selection: $kind) {
                        ForEach(GroupKind.allCases) { option in
                            Text(option.displayName).tag(option)
                        }
                    }
                    MacTextEditor(placeholder: "Description (optional)", text: $details)
                        .autocorrectionDisabled(true)
                    MacTextEditor(placeholder: "When & where you meet (optional)", text: $meetingInfo)
                        .autocorrectionDisabled(true)
                }
                Section("Color") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(SubjectPalette.swatches) { swatch in
                                Button { colorHex = swatch.hex } label: {
                                    Circle()
                                        .fill(Color(hex: swatch.hex))
                                        .frame(width: 26, height: 26)
                                        .overlay(Circle().strokeBorder(palette.textPrimary, lineWidth: colorHex == swatch.hex ? 2 : 0))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(swatch.name) color")
                                .accessibilityAddTraits(colorHex == swatch.hex ? [.isSelected] : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Icon") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(symbols, id: \.self) { symbol in
                                Button { symbolName = symbol } label: {
                                    Image(systemName: symbol)
                                        .font(.title3)
                                        .foregroundStyle(symbolName == symbol ? palette.primary : palette.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(symbol.replacingOccurrences(of: ".", with: " ")) icon")
                                .accessibilityAddTraits(symbolName == symbol ? [.isSelected] : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Who can do what") {
                    Picker("Post in chat", selection: $whoCanPost) {
                        Text("Any member").tag(GroupRole.member)
                        Text("Organizers & owner").tag(GroupRole.organizer)
                        Text("Owner only").tag(GroupRole.owner)
                    }
                    Picker("Add events & reminders", selection: $whoCanAdd) {
                        Text("Any member").tag(GroupRole.member)
                        Text("Organizers & owner").tag(GroupRole.organizer)
                        Text("Owner only").tag(GroupRole.owner)
                    }
                }
                Section("Joining & privacy") {
                    Toggle("Require approval to join", isOn: $requiresApproval)
                    Toggle("Members can see the roster", isOn: $rosterVisible)
                    Toggle("Share free/busy for meeting times", isOn: $freeBusyShared)
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Cancel", action: dismiss.callAsFunction)
                Button("Create", action: create)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(!canSave)
            }
            .padding()
        }
        .frame(width: 440, height: 520)
        .onAppear {
            if let defaultCommitment {
                if name.isEmpty { name = defaultCommitment.name }
                colorHex = defaultCommitment.colorHex
                kind = .classGroup
            }
        }
    }

    private func create() {
        let group = MeetGroup(name: name.trimmingCharacters(in: .whitespaces),
                              colorHex: colorHex,
                              symbolName: symbolName,
                              joinCode: JoinCode.generate(),
                              notes: details,
                              commitment: defaultCommitment)
        group.kind = kind
        group.meetingInfo = meetingInfo
        group.requiresApproval = requiresApproval
        group.rosterVisible = rosterVisible
        group.freeBusyShared = freeBusyShared
        group.whoCanPost = whoCanPost
        group.whoCanAdd = whoCanAdd
        context.insert(group)
        context.insert(GroupMember(name: myName, role: .owner, email: myEmail, group: group))
        Task { @MainActor in await GroupSync.push(context: context) }
        dismiss()
    }
}

struct JoinGroupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]

    let palette: Palette
    @State private var code = ""
    @State private var busy = false
    @State private var errorText: String?
    @State private var infoText: String?

    private var canJoin: Bool { code.trimmingCharacters(in: .whitespaces).count >= 4 }
    private var signedIn: Bool { Backend.shared.isConfigured && Backend.shared.signedInEmail != nil }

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
                Text("Join a group").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("Code") {
                    MacTextField(placeholder: "6-character code", text: $code, focusOnAppear: true)
                }
                Section {
                    Text(signedIn
                         ? "Enter the code the group's owner shared with you — you'll join the real group right away."
                         : "Sign in first to join a real group. Without signing in, this just makes a local group to explore.")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                    if let errorText {
                        Text(errorText)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(palette.danger)
                    }
                    if let infoText {
                        Text(infoText)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(palette.success)
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Cancel", action: dismiss.callAsFunction)
                Button(busy ? "Joining…" : "Join", action: join)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(!canJoin || busy)
            }
            .padding()
        }
        .frame(width: 440, height: 360)
    }

    private func join() {
        let clean = code.trimmingCharacters(in: .whitespaces).uppercased()
        if signedIn {
            busy = true
            errorText = nil
            infoText = nil
            Task { @MainActor in
                let role = await Backend.shared.joinByCode(clean)
                if let role {
                    await GroupSync.pull(context: context)
                    busy = false
                    if role == "pending" {
                        infoText = "Request sent! This group needs the owner's approval — it's in your sidebar and unlocks once they approve you."
                    } else {
                        dismiss()
                    }
                } else {
                    busy = false
                    errorText = "No group found with code \(clean). Double-check it with whoever shared it."
                }
            }
        } else {
            let group = MeetGroup(name: "Group \(clean)", joinCode: clean)
            context.insert(group)
            context.insert(GroupMember(name: myName, role: .member, email: myEmail, group: group))
            dismiss()
        }
    }
}
