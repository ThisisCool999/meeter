import SwiftUI
import SwiftData

struct WelcomeView: View {
    @Environment(AppActions.self) private var actions
    @Environment(\.a11y) private var a11y

    let palette: Palette

    @State private var bounce = false
    @State private var appeared = false
    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 42
    @Query private var settingsList: [AppSettings]

    private var signedInEmail: String? {
        if Backend.shared.isConfigured { return Backend.shared.signedInEmail }
        let local = settingsList.first?.userEmail ?? ""
        return local.isEmpty ? nil : local
    }

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            scene
                .scaleEffect(appeared ? 1 : 0.8)
                .opacity(appeared ? 1 : 0)
                .accessibilityHidden(true)
            VStack(spacing: 10) {
                Text("Hi there! 👋")
                    .font(.system(size: heroSize, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.textPrimary)
                Text("Welcome to Meeter")
                    .font(.system(.title2, design: .rounded).weight(.semibold))
                    .foregroundStyle(palette.primary)
                Text("Let's make this school year feel easy\nand a little bit fun.")
                    .font(.system(.title3, design: .rounded))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
            VStack(spacing: 12) {
                bigButton("Continue into Meeter", icon: "arrow.right.circle.fill", filled: true, action: finish)
                bigButton("Set up my schedule", icon: "calendar", filled: false, action: startSetup)
                if let email = signedInEmail {
                    signedInRow(email)
                } else {
                    bigButton("Sign in with email", icon: "envelope.fill", filled: false, action: startSignIn)
                }
                bigButton("Take a quick tour", icon: "sparkles", filled: false, action: startTour)
            }
            .frame(maxWidth: 340)
            Spacer()
            Spacer()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(colors: [palette.background, palette.celebrate.opacity(0.14)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
        .onAppear {
            if a11y.reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) { appeared = true }
                bounce.toggle()
            }
        }
    }

    private var scene: some View {
        ZStack {
            Circle()
                .fill(palette.celebrate.opacity(0.18))
                .frame(width: 190, height: 190)
            Circle()
                .fill(palette.secondary.opacity(0.14))
                .frame(width: 150, height: 150)
            Image(systemName: "sun.max.fill")
                .font(.system(size: 92))
                .foregroundStyle(palette.celebrate)
                .symbolEffect(.bounce, value: bounce)
            Image(systemName: "sparkles")
                .font(.system(size: 28))
                .foregroundStyle(palette.secondary)
                .offset(x: 78, y: -66)
            Image(systemName: "heart.fill")
                .font(.system(size: 20))
                .foregroundStyle(palette.primary.opacity(0.85))
                .offset(x: -80, y: 60)
            Image(systemName: "star.fill")
                .font(.system(size: 16))
                .foregroundStyle(palette.warning.opacity(0.8))
                .offset(x: 64, y: 70)
        }
    }

    private func bigButton(_ title: String, icon: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                Text(title).font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity)
            .background(filled ? palette.primary : palette.surface)
            .foregroundStyle(filled ? Color.white : palette.textPrimary)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: filled ? 0 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func signedInRow(_ email: String) -> some View {
        Button(action: startSignIn) {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(palette.success)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Signed in")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                    Text(email)
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Text("Account")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(palette.primary)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Signed in as \(email)")
        .accessibilityHint("Manage your account")
    }

    private func startSetup() {
        actions.showWelcome = false
        actions.route = .scheduleSetup
    }

    private func startTour() {
        actions.showWelcome = false
        actions.route = .tutorial
    }

    private func startSignIn() {
        actions.route = .signIn
    }

    private func finish() {
        actions.showWelcome = false
    }
}
