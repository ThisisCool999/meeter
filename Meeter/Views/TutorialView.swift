import SwiftUI

struct TutorialPage: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let blurb: String
    let bullets: [String]
    let tintHex: String
}

enum TutorialContent {
    static let pages: [TutorialPage] = [
        TutorialPage(icon: "hand.wave.fill",
                     title: "Welcome to Meeter",
                     blurb: "A calm home for your whole school life — classes, homework, grades, and clubs. Here's the quick tour.",
                     bullets: ["Everything organizes around your classes",
                               "Your real grades power real motivation",
                               "Use as much or as little as you like"],
                     tintHex: "CB6B4A"),
        TutorialPage(icon: "books.vertical.fill",
                     title: "Classes are your hub",
                     blurb: "Add each class and it becomes its own sidebar row — its homework, grades, materials, and events live inside.",
                     bullets: ["First, set your schedule: weekly, A/B, or a day cycle",
                               "Tap “Add class” in the sidebar to start",
                               "Give each a color and an icon"],
                     tintHex: "5B7C99"),
        TutorialPage(icon: "checklist",
                     title: "Reminders & notifications",
                     blurb: "Add to-dos and events. Give one a due date and Meeter notifies you — even when it's closed.",
                     bullets: ["Notifications fire at the due time (set a lead to be reminded earlier)",
                               "Mark an event as a test to catch clashes",
                               "Add anything from the + button"],
                     tintHex: "C99A3F"),
        TutorialPage(icon: "graduationcap.fill",
                     title: "See what you'll earn",
                     blurb: "Add categories and scores to a class for a projected grade and a school-wide GPA — every number is real, never faked.",
                     bullets: ["Tasks show “+3% if you ace it”, from your numbers",
                               "Weighted & unweighted GPA in the Grades tab"],
                     tintHex: "8A6A86"),
        TutorialPage(icon: "person.3.fill",
                     title: "Groups for clubs & classes",
                     blurb: "Private, invite-by-code spaces. Chat, plan meetings around everyone's free time, and share assignments.",
                     bullets: ["Each group is its own sidebar row — click to open it",
                               "Share a join code; classmates accept the invite",
                               "Shared assignments drop into members' to-dos"],
                     tintHex: "C57F86"),
        TutorialPage(icon: "paintpalette.fill",
                     title: "Make it yours",
                     blurb: "Meeter bends to you — pick a theme and tune the comfort options in Settings.",
                     bullets: ["7 cozy themes; turn streaks or gamification off anytime",
                               "Accessibility: bigger text, higher contrast, reduced motion",
                               "Reopen this tour from Help (⌘/) — a great first step is adding your classes"],
                     tintHex: "E8A04B")
    ]
}

struct TutorialView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.a11y) private var a11y

    let palette: Palette
    var onFinish: (() -> Void)? = nil

    @State private var index = 0

    private let pages = TutorialContent.pages
    private var page: TutorialPage { pages[index] }
    private var isLast: Bool { index == pages.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("\(index + 1) of \(pages.count)")
                    .font(.system(.caption, design: .rounded).weight(.medium))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Button(onFinish == nil ? "Close" : "Skip tour", action: finish)
                    .buttonStyle(.plain)
                    .foregroundStyle(palette.textSecondary)
            }
            .padding()
            Divider()

            Spacer(minLength: 0)
            pageBody
                .padding(.horizontal, 36)
                .id(index)
                .transition(transition)
            Spacer(minLength: 0)

            dots
                .padding(.bottom, 8)
            Divider()
            footer
        }
        .frame(width: 540, height: 600)
        .background(palette.background)
    }

    private var pageBody: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(Color(hex: page.tintHex).opacity(0.16))
                    .frame(width: 130, height: 130)
                Image(systemName: page.icon)
                    .font(.system(size: 56))
                    .foregroundStyle(Color(hex: page.tintHex))
            }
            .accessibilityHidden(true)

            Text(page.title)
                .font(.system(.title, design: .rounded).weight(.bold))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)

            Text(page.blurb)
                .font(.system(.title3, design: .rounded))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(page.bullets, id: \.self) { bullet in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(Color(hex: page.tintHex))
                            .accessibilityHidden(true)
                        Text(bullet)
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(palette.textPrimary)
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private var dots: some View {
        HStack(spacing: 7) {
            ForEach(pages.indices, id: \.self) { dot in
                Circle()
                    .fill(dot == index ? palette.primary : palette.border)
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityHidden(true)
    }

    private var footer: some View {
        HStack {
            Button("Back", action: back)
                .buttonStyle(.bordered)
                .disabled(index == 0)
            Spacer()
            Button(isLast ? "Done" : "Next") {
                if isLast { finish() } else { advance() }
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.primary)
            .keyboardShortcut(.defaultAction)
        }
        .padding()
    }

    private var transition: AnyTransition {
        a11y.reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: .trailing).combined(with: .opacity),
            removal: .move(edge: .leading).combined(with: .opacity)
        )
    }

    private func finish() {
        if let onFinish { onFinish() } else { dismiss() }
    }

    private func advance() {
        guard index < pages.count - 1 else { return }
        changeIndex(index + 1)
    }

    private func back() {
        guard index > 0 else { return }
        changeIndex(index - 1)
    }

    private func changeIndex(_ newValue: Int) {
        if a11y.reduceMotion {
            index = newValue
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { index = newValue }
        }
    }
}
