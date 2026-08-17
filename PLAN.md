# Meeter — canonical plan

A calm, low-stress macOS reminder + planner for **rising high schoolers** (new freshmen). The job it does: scaffold the jump from one teacher and a simple routine to many classes, rotating days, deadlines, and after-school commitments — without adding pressure.

App name: **Meeter**.

Detailed v1 functional spec (every function, goal, and acceptance criterion): see **[V1_SPEC.md](V1_SPEC.md)**.

## Locked decisions

- **Platform:** native macOS app, SwiftUI, deployment target macOS 14. Never a phone app.
- **Local data:** SwiftData is the on-device source of truth (offline-first, instant UI).
- **Backend:** Supabase (Postgres + Row Level Security) behind a `SyncService` protocol → `SupabaseSyncService`. Auth = Sign in with Apple. v0 ships with `LocalOnlySyncService` so the app runs with no backend; Supabase is added later (see SETUP.md and supabase/schema.sql).
- **Reminders:** local `UserNotifications`, scheduled on-device in a rolling 64-notification window. The core loop needs no server.
- **Distribution:** Mac App Store (sandboxed). $99/yr Apple Developer account for notarization/TestFlight.

## Audience truth

No two students have the same setup — different schedule systems, course loads, after-school lives, brains, and home situations. So personalization here is two things:
1. Match each student's reality (their schedule, classes, commitments).
2. Let each student dial the app to their needs — including turning gamification off. Autonomy is the feature.

## v1 scope

- Schedule-aware reminders. Flexible schedule systems: weekly · A/B rotation · N-day cycle · custom named day-types. Rotation counts by school-day and skips weekends/holidays.
- Commitments model covering classes **and** sports/clubs/jobs/lessons/family/service — not just classes.
- Reminders + schedule-derived rules; mark-done.
- Today view, Week view, MenuBarExtra glance, passing-period "next up".
- **Gentle, personalized streaks** (see below).
- Core personalization: named themes, per-subject color + icon + label, gamification on/off, accessibility basics, reminder timing.
- **Goal-based motivation:** every task shows its real-world payoff, not just the chore (see below).
- Student-set goals + a lightweight grade model powering real grade/GPA projections.
- Holiday / no-school awareness so schedule and streaks respect the calendar.

## Gentle streaks (non-negotiable design)

A Duolingo-style guilt streak is wrong for anxious freshmen. These reduce pressure:

- You choose what it measures (show up · finish what's due · custom goal).
- School-calendar aware: weekends/holidays/breaks are neutral, never breaks.
- Grace/freeze days auto-cover a missed day; sick/day-off marking, no penalty.
- Positive framing only; no red, no nagging.
- No shame on reset; a lifetime "days shown up" count that never resets.
- Private by default; friend comparison is opt-in, later.
- Cozy metaphor (a growing plant), not a cold counter.
- Fully optional — a great plain planner without it.

## Goal-based & outcome-driven (motivation)

The app doesn't just show *what to do* — it shows *what you'll get* for doing it. Every task is tied to its real-world payoff, so the answer to "why bother?" is always on screen. This is a core motivational identity, not a side feature.

Payoff types, most to least concrete:

- **Grade impact** — computed from the real gradebook. "Turn in the Biology lab (15% of the grade) → projected 88% → 91%."
- **Goal progress** — student-set goals (a target grade, honor roll, "finish the semester strong"). "→ 75% toward your B+ in Chemistry."
- **GPA impact** — "An A in Algebra → GPA 3.6 → 3.7."
- **Streak / garden growth** — ties to the gentle streak.
- **Freedom** — the calm reward: "Finish these 3 and you're done — free evening." On-brand for a low-stress app.

Where it shows: each reminder carries a small payoff chip; Today leads with "what you'll gain today"; a Goals view shows each goal, its progress, and exactly what's left to reach it.

**Honesty principle (non-negotiable):** reward numbers must be real, never fabricated.

- Grade/GPA deltas are arithmetic from actual category weights + scores — not invented.
- Projections label their assumption ("if you ace it" vs "at your current average") and flag "early estimate" when there's little data.
- Never claim false causation ("do this → +5%"). When a number can't be computed, show progress toward the student's *own* goal instead.
- Outcome visibility is dial-able — grade-anxious students can hide projections (same autonomy as gamification on/off).

This pulls a lightweight grade-projection + goals model into v1 (enough to compute payoffs); the full gradebook / GPA-everywhere matures in 2.0.

## Styling

Calm and cozy. Default theme **Latte** — warm but light: a near-white cream background (`#FDFAF4`), terracotta accent, sage. The sidebar / menu list uses a darker shade than the main content; each theme defines its own darker `sidebar` tone. SF Rounded throughout. Soft tactile cards (rounded, gentle shadow, subtle border). Named themes: Latte (default), Harbor, Matcha, Sakura, Dusk, Honey, Cocoa. Per-subject color is always paired with an icon + label (never color alone). Optional mascot. Motion is gentle and respects Reduce Motion.

## Adaptive / small-window

macOS apps get resized (Split View, Stage Manager, small windows). Single-column compact layout when narrow; `NavigationSplitView` three-pane when wide; sensible minimum window size; Dynamic Type and VoiceOver friendly.

## Data model (SwiftData)

- `ScheduleConfig` — system, cycleLength, anchorDate, dayTypeNames, weekendsOff, term dates.
- `SchoolDayException` — date, isSchoolDay, label, forcedDayTypeIndex.
- `Commitment` — name, kind, level, teacher, room, colorHex, symbolName; has many `MeetingSlot`, many `ReminderItem`.
- `MeetingSlot` — weekday (weekly) or dayTypeIndex (rotation/cycle), start/end minutes, room override.
- `ReminderItem` — title, due date, lead offsets, isDone, completedAt; optional grade points/weight + category, so finishing it feeds the grade projection.
- `DayRecord` — per-day show-up history powering streaks and future stats.
- `AppSettings` — personalization + streak preferences.
- `Goal` — kind (course grade / GPA / honor roll / custom), target value, optional linked course; progress is derived.
- `GradeCategory` (name + weight, per course) and `GradeEntry` (points earned/possible, category, optional link to the `ReminderItem` that produced it).

## Schedule engine

`ScheduleEngine` is pure (value-type inputs) so the rotation math is unit-testable. `resolve(date:)` returns whether it's a school day and which day-type, by counting school days from the anchor (skipping weekends + no-school exceptions). `SchedulePlanner` adapts SwiftData models into engine inputs and builds display rows.

## Outcome & grade projection engine

Pure and testable, like the schedule and streak engines. `projectedGrade(categories, entries)` returns a percent from weighted category averages; `impact(of task)` = projected-with-it-done minus projected-without (the "+__" payoff); `goalProgress(goal, …)` returns a fraction. The target-score assumption is an explicit parameter so the UI can show "if you ace it" vs "at your current average", and projections expose a confidence flag so early-term estimates are labeled as such. No fabricated numbers ever leave this engine.

## Groups — the social core (v2.0, the headline feature)

> **This is planned to be the most important part of the app.** The schedule / reminders / streaks / goals are the single-student core; **Groups** is what turns Meeter into a place students return to and organize their whole school life around.

**The idea.** A student creates **many private groups** — one per club, class, sports team, friend group, study group, family — and runs that slice of their life from it. Groups are **invite-only by code**: the creator gets a join code (and/or link); only people with the code can enter and are granted access. Each group has its own color/icon, roster, chat, events, and shared reminders, so a student's group list itself becomes an organizer (Chess Club · AP Bio P3 · Soccer · the friend group · Robotics · Family).

**Why it fits here.** The app already knows each member's schedule — so a group can do what a generic chat can't: find when everyone is free, send class-aware reminders, and organize around real timetables. This is also exactly why the backend is **Supabase** (cross-user data + Row Level Security + real-time), not CloudKit.

**Power hierarchy (roles), with escalating powers:**
- **Owner** — created the group; full control; delete, transfer ownership, promote/demote.
- **Organizer / Admin** — post announcements, create meetings/events, **share or assign reminders**, manage membership, moderate chat.
- **Member** — chat, RSVP, receive shared reminders/events, see the group calendar.
- **Viewer (optional)** — read-only (e.g., a parent or prospective member).

**Different access levels (per-group settings).** Who can post · who can add reminders · code-only vs approval-required joining · whether the roster is visible · whether free/busy is shared. Each group is configured independently.

**Cross-user / interactive functions:**
- **Messaging** — real-time group chat (pinned announcements; DMs later).
- **Organize meetings** — propose a meeting and the app suggests times when the group is free by reading members' schedules (sharing coarse free/busy, opt-in, not full detail); members RSVP; the agreed meeting lands in everyone's Week.
- **Help set reminders** — anyone (per access) can suggest a reminder to the group ("permission slips due Friday"); members accept it into their personal list.
- **Shared events / group calendar** — group events appear in members' Today/Week.

**Room to grow (more functions to explore):** polls & sign-ups, attendance/check-in, role badges, shared files/links, activity notifications, "who's coming" lists, recurring meetings, sub-groups/channels.

**Safety & privacy (non-negotiable — members are minors).** Join-by-code keeps groups private; free/busy sharing is opt-in and coarse; anything pushed into a student's app is reviewable and removable by them; owners get moderation tools; reporting/blocking; all data scoped per-membership via RLS. A real safety pass is required before launch.

## Roadmap 2.0

**Headline: Groups (above).** Alongside it: homework tracker by class · materials checklist · full gradebook + GPA across all courses + transcript outlook (a lightweight projection slice ships in v1) · predictive study-outcome ranges (honestly labeled) · assessment-conflict calendar ("3 tests same day") · service-hours + activity log · project-breakdown templates · teacher contacts/extra-help · rotating-drop schedules · parent view + opt-in friend comparison · desktop/Notification-Center widget · deeper accessibility (dyslexia font) + localization.

## Roadmap 3.0 — Organizers

**Organizers can add reminders directly into members' student apps.** This is the escalation of "help set reminders": where v2 *suggests* a reminder (the member accepts), a 3.0 **Organizer** (club leader, coach, teacher) can **push** a reminder that auto-appears in members' personal lists — gated by each member opting in to "let this group's organizers add reminders," and always reviewable and removable. Needs server-initiated push (APNs). The trust + consent model is the hard part, especially for minors, and must be designed carefully.

## Build status

- [x] Project scaffold (Xcode project, models, theme, engines, sync stub)
- [x] Compile-verified with xcodebuild (Xcode 26.5, BUILD SUCCEEDED)
- [x] Schedule rotation logic runtime-verified (A/B, weekend skip, holiday shift)
- [x] Cute welcome page, "+" add & clickable edit (reminders + subjects), whiter menu bar
- [x] Week day-detail (tap a day) + macOS menu-bar commands (New ⌘N / ⌘⇧N, Go ⌘1–4); sample-week demo removed
- [x] Single-sheet editor routing via `EditorRoute` + add reminders/classes from the day schedule + auto-focused fields
- [x] Manual return-to-welcome (Go ▸ Welcome Screen / Settings button) + app-delegate activation fix attempt for the text-input bug (MenuBarExtra suspected)
- [x] App renamed to **Meeter**; welcome shows every launch; **MenuBarExtra removed** — confirmed that fixed the text-input bug
- [x] **Groups — local scaffold** (the north star): Groups tab, create group + shareable join code, roles (Owner/Organizer/Member/Viewer), group **chat** + members + meetings/events. Local-only SwiftData; cross-user joining/sync pending Supabase.
- [x] Goals + grade-projection model: per-class gradebook (categories/weights/scores) + pure `OutcomeEngine` (runtime-verified) → projected grade % + letter in each class hub
- [x] Per-task payoff chips: a task can count toward a grade category (+ points); shows "{class}: now% → ace% if you ace it" on the task, computed honestly (only when there's data)
- [x] **School-calendar import (.ics):** pure `ICSParser` (runtime-verified — line-unfolding, exclusive all-day DTEND, multi-day expansion, keyword no-school detection) → `CalendarImportView` picks a file, pre-checks likely holidays, manual add + delete; reachable from Week + Settings. Rotation & streaks already honor these `SchoolDayException`s
- [x] **Guided schedule-setup** (`ScheduleSetupView`): pick weekly / A/B / numbered-cycle, name your day-types, set the rotation's first day + weekends-off — with a **live next-7-days preview** computed from the pure engine so A/B lands visibly right. Welcome's "Set up my schedule" now opens it; also in Week ("Edit schedule") + Settings
- [x] Notification scheduling wired to data (local UserNotifications: in-context permission, refresh on launch + reminder save/delete, Settings turn-on + test button)
- [x] Class-tabs restructure: sidebar = Overview + live color-tagged **Classes** list; each class opens a per-class hub (its schedule + homework/tasks scoped to it; add-task pre-fills the class)
- [x] Goals feature: a Goals tab to record goals (title/notes/target date, complete)
- [x] **Small events** (one-off calendar items, distinct from to-dos & recurring classes): `EventItem` model + lightweight `EventEditor` (title, all-day/start-end, location, color, optional class link, optional heads-up notification). Shows in Today ("Today's events"), Week day cards, the day-schedule sheet, and the class hub (events linked to that class). Notifications extended via `EventWindowBuilder`. Add from the toolbar +, ⌘⇧E, or any of those sections
- [x] **Accessibility pass:** wired the three previously-dead comfort toggles — **Reduce motion** (gates Welcome animation; also honors the system setting), **Higher contrast** (deepens text + outlines via a `Palette.highContrastVariant`), **Easier-to-read spacing** (root `lineSpacing`) — all flowing through a new `A11yFlags` environment. VoiceOver: ~39 labels/hints/decorative-hides across the daily flows (rows read as one combined element, icon-only +/trash/send/toggle buttons labeled, decorative art hidden). Dynamic-Type-scaling hero + grade numbers via `@ScaledMetric`. Honest relabel of the dyslexia toggle (it adjusts spacing, not the font face)
- [x] **v2 local features pulled forward** (everything in 2.0 that needs no backend):
  - **School-wide GPA + transcript outlook** — pure `GPAEngine` (4.0 scale, Honors +0.5 / AP·IB·Dual +1.0, credit-weighted; runtime-verified 11/11) + a `Grades` tab showing weighted & unweighted GPA and every course's %, letter, and points. Classes gained `level`, `credits`, surfaced in the editor.
  - **Assessment-conflict calendar** ("3 tests same day") — pure `ConflictDetector` (runtime-verified 9/9) over assessment events + graded reminders via `AssessmentRadar`; flags heavy days on the Week cards and a "busy days ahead" banner on Today. Events gained an "is a test/quiz" toggle.
  - **Materials checklist** per class (`MaterialItem`, check/add/delete inline in the class hub).
  - **Teacher contacts + extra-help** per class (email as a tappable mailto, extra-help hours), shown in the class hub.
  - **Service-hours + activity log** (`ServiceEntry` model + `Service` tab with running totals + editor; optional class link).
  - **Project-breakdown templates** — `ProjectPlannerView` turns a big project + due date into staggered sub-task reminders (Essay/Presentation/Test/Lab/Reading templates); from the class hub or toolbar.
  - Deferred (need backend or a separate target): parent view + friend comparison (Supabase), Notification-Center/desktop widget (Widget Extension + App Group), rotating-drop schedules (engine rework), localization.
- [x] **App icon + themed dock icons:** warm terracotta squircle + cream checkmark, drawn by a shared AppKit `AppIconRenderer`. Same renderer (a) exports the static `AppIcon.appiconset` (all 10 macOS sizes 16–1024px; `ASSETCATALOG_COMPILER_APPICON_NAME` wired in the pbxproj, `CFBundleIconName` confirmed in the built app) and (b) **recolors the dock icon at runtime to the active theme** (`RootView.applyDockIcon` on launch + theme/contrast change). Reproducible generator kept at `scripts/export_icon.swift`
- [x] **Unit-test target** (`MeeterTests`): added a real second target to the hand-authored `.xcodeproj` (synchronized group + `TEST_HOST`/`BUNDLE_LOADER` + target dependency + shared `Meeter.xcscheme`). **16 tests pass** via `xcodebuild test -scheme Meeter` covering all six pure engines — schedule rotation, streak (freeze/day-off), outcome/grade projection, GPA, assessment-conflict detection, and ICS parsing. `@testable import Meeter`, runs headlessly.
- [x] **Groups × classes + shared free-times:** a group can belong to a class (`MeetGroup.commitment`) — the class hub shows **Open** (its group) or **Create** (pre-named, class-colored, linked), and the group header/list show the class. **Share your free-times:** pure `AvailabilityGrid` (28-cell weekly grid, 4 day-parts × 7 days; mask ops + common-free intersection + "meetable" filter; runtime-verified 16/16 + 3 in-target tests) + `AvailabilityPlanner` (auto-fills your busy blocks from your real next-7-days schedule). In a group you "Share my free times" → an editable grid (tap to adjust) and a **"when everyone's free"** best-times list (intersection across members who shared).
- [x] **Groups — nudges, real invites, owner delete:** (1) contextual "Coordinate with your class — make a group" card in every class hub (opens group creation pre-named after the class via `EditorRoute.newGroup`), plus stronger Groups empty-state copy; (2) **removed the fake "add member by name" flow** — the members "+" is now an **Invite** button showing the join code + copy-code/copy-invite (you can't hand-type fake people; real members join by code); (3) **owner-only "Delete group"** (confirmation dialog), shown only when you're the group's owner.
- [x] **In-app tutorial** (`TutorialView`): a friendly 10-page "How Meeter works" tour (classes → schedule → reminders/events → grades/GPA → conflicts/projects → streaks/goals → service → groups), on-brand with the Welcome screen, reduce-motion aware. Four entry points: Welcome "Take a quick tour", toolbar **?**, **Help ▸ How Meeter Works (⌘/)**, and Settings ▸ Help.
- [ ] Supabase package + sync implementation
