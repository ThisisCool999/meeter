import SwiftUI
import SwiftData

struct SignInView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppActions.self) private var actions
    @Query private var settingsList: [AppSettings]
    @FocusState private var emailFocused: Bool

    let palette: Palette

    @State private var emailDraft = ""
    @State private var passwordDraft = ""
    @State private var busy = false
    @State private var errorText: String?
    @State private var infoText: String?
    @State private var confirmingDelete = false
    @State private var recovering = false
    @State private var codeSent = false
    @State private var codeDraft = ""
    @State private var newPasswordDraft = ""

    private var settings: AppSettings? { settingsList.first }
    private var configured: Bool { Backend.shared.isConfigured }
    private var localEmail: String { settings?.userEmail ?? "" }

    private var signedIn: Bool {
        configured ? (Backend.shared.signedInEmail != nil) : !localEmail.isEmpty
    }
    private var displayEmail: String {
        configured ? (Backend.shared.signedInEmail ?? "") : localEmail
    }

    private var emailValid: Bool {
        let trimmed = emailDraft.trimmingCharacters(in: .whitespaces)
        return trimmed.contains("@") && trimmed.contains(".") && trimmed.count >= 5
    }
    private var canSubmit: Bool {
        configured ? (emailValid && passwordDraft.count >= 6) : emailValid
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Account").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    noticeCard
                    if signedIn {
                        signedInCard
                        if configured {
                            deleteAccountCard
                        }
                    } else if recovering {
                        recoveryCard
                    } else {
                        credentialsCard
                    }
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
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            footer
        }
        .frame(width: 460, height: 520)
        .background(palette.background)
        .onAppear { if !signedIn { emailFocused = true } }
        .confirmationDialog("Delete your account? This permanently removes your account and everything synced to it — including groups you own, for all their members. It can't be undone.",
                            isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete my account", role: .destructive) { deleteAccount() }
            Button("Cancel", role: .cancel) { }
        }
    }

    private var deleteAccountCard: some View {
        CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Delete account")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Text("Permanently deletes your account and everything synced to it: groups you own (for everyone in them), your memberships, messages, shared free times, and pending invites. Your local planner — classes, to-dos, grades — stays on this Mac. This can't be undone.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                Button(busy ? "Working…" : "Delete my account…", role: .destructive) { confirmingDelete = true }
                    .buttonStyle(.bordered)
                    .tint(palette.danger)
                    .disabled(busy)
            }
        }
    }

    private func deleteAccount() {
        busy = true
        errorText = nil
        infoText = nil
        let email = displayEmail
        Task { @MainActor in
            if await Backend.shared.deleteAccount() {
                purgeSyncedGroups(email: email)
                settings?.userEmail = ""
                emailDraft = ""
                passwordDraft = ""
                infoText = "Your account and its cloud data are deleted. Your local planner is still on this Mac."
            } else {
                errorText = Backend.shared.syncStatus
            }
            busy = false
        }
    }

    private func purgeSyncedGroups(email: String) {
        let clean = email.lowercased()
        guard !clean.isEmpty else { return }
        let groups = (try? context.fetch(FetchDescriptor<MeetGroup>())) ?? []
        for group in groups where group.serverConfirmed && group.members.contains(where: { $0.email.lowercased() == clean }) {
            for reminder in group.reminders where !reminder.uuid.isEmpty {
                let uuid = reminder.uuid
                let descriptor = FetchDescriptor<ReminderItem>(predicate: #Predicate { $0.sourceGroupReminderUUID == uuid })
                if let copies = try? context.fetch(descriptor) { for copy in copies { context.delete(copy) } }
            }
            context.delete(group)
        }
        try? context.save()
    }

    private var noticeCard: some View {
        CozyCard(palette: palette) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: configured ? "lock.shield" : "clock.badge.checkmark")
                    .font(.title3)
                    .foregroundStyle(configured ? palette.primary : palette.warning)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(configured ? "Sign in with your email" : "Accounts aren't live yet")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                    Text(configured
                         ? "Type your email and password, then press Continue. First time? We email you a confirmation link — it may open a blank \"localhost\" page that won't load, and that's totally normal. Just come back here and press Continue again; your email is already confirmed. Forgot your password? Tap the link below the password box."
                         : "Signing in saves your email on this Mac so your groups know it's you. Real cross-user groups — adding or viewing classmates by email — turn on in a future update. Wait for further updates 🌱")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }

    private var credentialsCard: some View {
        CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                Text(configured ? "Email & password" : "Sign in with your email")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                MacTextField(placeholder: "you@example.com", text: $emailDraft, focusOnAppear: true, bordered: true, onSubmit: { if !configured { submit() } })
                    .disabled(busy)
                    .accessibilityLabel("Email address")
                if configured {
                    MacTextField(placeholder: "Password (6+ characters)", text: $passwordDraft, bordered: true, secure: true, onSubmit: submit)
                        .disabled(busy)
                        .accessibilityLabel("Password")
                    Button("Forgot password?") { startRecovery() }
                        .buttonStyle(.plain)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.primary)
                        .disabled(busy)
                }
            }
        }
    }

    private var recoveryCard: some View {
        CozyCard(palette: palette) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Reset your password")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(palette.textPrimary)
                Text("We'll email you a 6-digit code — no link to click. Type the code here with a new password.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                MacTextField(placeholder: "you@example.com", text: $emailDraft, focusOnAppear: true, bordered: true, onSubmit: { if !codeSent { sendCode() } })
                    .disabled(busy || codeSent)
                    .accessibilityLabel("Email address")
                if codeSent {
                    MacTextField(placeholder: "6-digit code", text: $codeDraft, bordered: true)
                        .disabled(busy)
                        .accessibilityLabel("Reset code")
                    MacTextField(placeholder: "New password (6+ characters)", text: $newPasswordDraft, bordered: true, secure: true, onSubmit: completeReset)
                        .disabled(busy)
                        .accessibilityLabel("New password")
                    Button(busy ? "Resetting…" : "Reset & sign in") { completeReset() }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                        .disabled(codeDraft.count < 4 || newPasswordDraft.count < 6 || busy)
                    Button("Send a new code") { sendCode() }
                        .buttonStyle(.plain)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(palette.primary)
                        .disabled(busy)
                } else {
                    Button(busy ? "Sending…" : "Email me a code") { sendCode() }
                        .buttonStyle(.borderedProminent)
                        .tint(palette.primary)
                        .disabled(!emailValid || busy)
                }
                Button("← Back to sign in") { backToSignIn() }
                    .buttonStyle(.plain)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                    .disabled(busy)
            }
        }
    }

    private var signedInCard: some View {
        CozyCard(palette: palette) {
            HStack(spacing: 12) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.title2)
                    .foregroundStyle(palette.primary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Signed in as")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                    Text(displayEmail)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                        .textSelection(.enabled)
                }
                Spacer()
                Button("Sign out", role: .destructive, action: signOut)
                    .buttonStyle(.bordered)
                    .tint(palette.danger)
            }
        }
    }

    private var footer: some View {
        HStack {
            Spacer()
            if signedIn {
                Button("Done", action: dismiss.callAsFunction)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .keyboardShortcut(.defaultAction)
            } else if recovering {
                Button("Cancel", action: dismiss.callAsFunction)
            } else {
                Button("Cancel", action: dismiss.callAsFunction)
                Button(busy ? "Working…" : (configured ? "Continue" : "Sign in"), action: submit)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(!canSubmit || busy)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
    }

    private func submit() {
        guard canSubmit else { return }
        let email = emailDraft.trimmingCharacters(in: .whitespaces).lowercased()
        if configured {
            busy = true
            errorText = nil
            infoText = nil
            Task { @MainActor in
                let problem = await Backend.shared.authenticate(email: email, password: passwordDraft)
                busy = false
                if let problem {
                    errorText = problem
                } else {
                    await finishAuthAndEnter(Backend.shared.signedInEmail ?? email)
                }
            }
        } else {
            settings?.userEmail = email
            actions.showWelcome = false
            dismiss()
        }
    }

    private func finishAuthAndEnter(_ resolved: String) async {
        settings?.userEmail = resolved
        actions.showWelcome = false
        GroupSync.backfillAuthorship(email: resolved, context: context)
        await GroupSync.push(context: context)
        await GroupSync.pull(context: context)
        dismiss()
    }

    private func startRecovery() {
        recovering = true
        codeSent = false
        codeDraft = ""
        newPasswordDraft = ""
        errorText = nil
        infoText = nil
    }

    private func backToSignIn() {
        recovering = false
        codeSent = false
        errorText = nil
        infoText = nil
    }

    private func sendCode() {
        let email = emailDraft.trimmingCharacters(in: .whitespaces).lowercased()
        guard emailValid else { errorText = "Enter your email first."; return }
        busy = true
        errorText = nil
        infoText = nil
        Task { @MainActor in
            let problem = await Backend.shared.sendPasswordReset(email: email)
            busy = false
            if let problem {
                errorText = problem
            } else {
                codeSent = true
                infoText = "Check your email for a 6-digit code (give it a minute), then enter it below with a new password."
            }
        }
    }

    private func completeReset() {
        let email = emailDraft.trimmingCharacters(in: .whitespaces).lowercased()
        let code = codeDraft.trimmingCharacters(in: .whitespaces)
        guard code.count >= 4, newPasswordDraft.count >= 6 else { return }
        busy = true
        errorText = nil
        infoText = nil
        Task { @MainActor in
            let problem = await Backend.shared.completePasswordReset(email: email, code: code, newPassword: newPasswordDraft)
            busy = false
            if let problem {
                errorText = problem
            } else {
                await finishAuthAndEnter(Backend.shared.signedInEmail ?? email)
            }
        }
    }

    private func signOut() {
        if configured {
            Task { @MainActor in
                await Backend.shared.signOut()
                GroupSync.resetLocalGroups(context: context)
                settings?.userEmail = ""
                emailDraft = ""
                passwordDraft = ""
                await NotificationScheduler.shared.refresh(context: context)
            }
        } else {
            settings?.userEmail = ""
            emailDraft = ""
        }
    }
}
