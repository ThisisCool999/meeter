# Meeter — v1 functional specification

This document defines **exactly what v1 must do (functions)** and **what it must achieve (goals)**. It is the precise companion to `PLAN.md` (vision/direction) and `SETUP.md` (build/run). Requirement IDs (G#, F#.#, N#, D#) are stable references. "MUST / SHOULD / MAY" carry their usual strength.

Target: native **macOS 14+** app, SwiftUI, SwiftData local-first, optional Supabase sync. Audience: rising high schoolers (new freshmen). Tone: calm, encouraging, low-stress.

---

## 1. Product goals (what v1 must achieve)

- **G1 — Fast time-to-value.** A brand-new student can enter their real schedule (including an A/B rotation) and see *today's actual classes* in roughly five minutes, with **no account and no internet** required.
- **G2 — Schedule truth.** For any date, the app correctly answers "is it a school day, and which day-type?" across weekly, A/B, and N-day-cycle systems, accounting for weekends and holidays. This is the foundation everything else reads from.
- **G3 — Reliable reminding.** Reminders fire as local notifications at the right time **even when the app is closed**, within a rolling scheduling window, and can be completed from the notification or the app.
- **G4 — Motivation through outcomes.** Every actionable item shows *what the student gains* by doing it — a computed grade/GPA change, progress toward a goal, streak growth, or "you're done → free time" — never just the chore. All reward numbers are **real**, never fabricated.
- **G5 — Gentle consistency.** Streaks encourage without punishing: school-calendar aware, grace days, fully optional, positive framing only.
- **G6 — Personal & inclusive.** Each student adapts the schedule system, subject colors, how much gamification they see, and accessibility options. The app is fully usable with VoiceOver, Dynamic Type, and Reduce Motion, and **never conveys meaning by color alone**.
- **G7 — Calm, adaptive UI.** Cozy aesthetic with a sidebar darker than the content; the window resizes gracefully down to small/compact sizes (Split View, Stage Manager) without breaking.
- **G8 — Private & offline-first.** Fully usable offline; minors' data minimized; optional cloud sync via Sign in with Apple with per-user row-level security.
- **G9 — Nothing lost, nothing faked.** Local-first persistence means data survives quit/crash/offline; the projection engine never emits a number it cannot justify.
- **G10 — Ship-ready.** Builds clean, runs sandboxed, is distributable via the Mac App Store, and its core logic is unit-tested.

---

## 2. Scope boundary

| Area | In v1 | Deferred (2.0) |
|---|---|---|
| Schedule systems | Weekly, A/B, N-day cycle, custom day-type names | Rotating-drop ("8 classes, 7 meet") schedules |
| Commitments | Classes + sports/clubs/job/lesson/family/service | Off-campus geofencing, travel time |
| Reminders | One-off + per-class lead reminders, mark-done | Natural-language quick-entry, sub-tasks |
| Notifications | Local, rolling window, actionable | Server push (announcements, parent nudges) |
| Grades | Lightweight per-course projection for payoffs | Full gradebook, GPA across all courses, transcript outlook |
| Goals | Course-grade / GPA / honor-roll / custom with progress | Shared/teacher-assigned goals |
| Motivation | Payoff chips, "what you'll gain today", Goals view | Predictive study-outcome ranges, friend comparison |
| Streaks | Gentle, optional, grace days, lifetime count | Leaderboards, social |
| Personalization | 7 themes, subject color+icon+label, gamification on/off | Custom user-made themes, alternate dock icons |
| Sync | SwiftData local; Supabase + Sign in with Apple | Realtime multi-device live sync, web/parent dashboard |
| Platform | macOS 14+ | iOS/iPadOS/web (explicitly never a phone app) |

---

## 3. Personas (grounding)

- **P1 — The overwhelmed new freshman.** First time with 6+ classes, a rotating schedule, and clubs. Needs structure and "what do I do now," low friction, calm tone.
- **P2 — The grade-motivated student.** Cares about GPA/honor roll; the payoff numbers drive them. Must be accurate.
- **P3 — The anxious/ADHD student.** Streaks/grades can stress them; needs to turn gamification and projections off, wants gentle reminders and a "you're done" close.
- **P4 — The accessibility-dependent student.** Uses VoiceOver / large text / reduced motion / is colorblind. The app must work fully for them.

---

## 4. Functional requirements

### F1 — Onboarding & schedule setup
- **F1.1** On first launch with no data, the app MUST seed a default `AppSettings` and an empty `ScheduleConfig`, and present a setup path (today's stop-gap: the **Subjects → Add sample week** action; v1 target: a guided onboarding).
- **F1.2** The student MUST be able to choose their schedule system (weekly / A/B / N-day cycle) and name the day-types in their school's language (e.g., "A/B", "Blue/Gold", "Day 1–6").
- **F1.3** For rotating systems, the student MUST set an **anchor date** (a known date and which day-type it was) so the rotation can be computed.
- **F1.4** The student MUST be able to add classes with name, day-type/weekday placement, start/end time, room, teacher, color, and icon.
- **F1.5** Onboarding MUST be skippable/resumable; partial setup MUST persist.
- **Acceptance:** from a fresh install, a student reaches a populated Today view in ≤ ~5 minutes (G1). No field is mandatory beyond what's needed to render a day.

### F2 — Schedule systems & rotation engine
- **F2.1** The engine MUST resolve any date to `{ isSchoolDay, dayTypeIndex?, dayTypeName? }`.
- **F2.2** **Weekly:** day-type is the weekday; classes are placed by weekday.
- **F2.3** **A/B and N-day cycle:** the day-type is computed by counting **school days** from the anchor (inclusive), skipping weekends (when `weekendsOff`) and any no-school exceptions, then indexing modulo cycle length.
- **F2.4** Weekends MUST be treated as non-school when `weekendsOff` is set (default true), and excluded from rotation counting.
- **F2.5** A `SchoolDayException` MUST be able to (a) mark a date as no-school (holiday) — excluded from rotation, or (b) force a specific day-type for a date (assembly/special schedule).
- **F2.6** Dates before the anchor resolve to non-school (outside the configured term).
- **Edge cases:** rotation must remain correct across a 3-day weekend and across a mid-week holiday (a holiday shifts subsequent day-types). DST changes MUST NOT shift day boundaries (use start-of-day in the user's calendar). 
- **Acceptance (G2):** unit tests cover A/B across a weekend, a holiday shifting the rotation, and weekly weekday mapping. (Already passing in `ScheduleEngineTests`.)

### F3 — Commitments (classes + activities)
- **F3.1** A `Commitment` MUST represent any recurring thing: class, sport, club, lesson, job, family, service, other.
- **F3.2** A commitment MUST hold name, kind, optional course level (Regular/Honors/AP/IB/Dual/Elective/Study Hall/Online/Off-campus), teacher, room, color hex, SF Symbol, notes.
- **F3.3** A commitment MUST have zero or more `MeetingSlot`s; each slot is placed by weekday (weekly) or day-type index (rotation/cycle), with start/end minutes and an optional room override.
- **F3.4** The student MUST be able to create, edit, and delete commitments and their slots; deleting a commitment cascades to its slots.
- **F3.5** Color MUST always be accompanied by the icon + name in the UI (never color alone — see F13).
- **Acceptance:** a class meeting only on A-days appears on A-days and never on B-days or weekends.

### F4 — Reminders & tasks
- **F4.1** A `ReminderItem` MUST hold a title, optional notes, optional due date/time, done state + completion timestamp, lead-offset list (minutes before due), and an optional link to a commitment.
- **F4.2** The student MUST be able to create, edit, complete, un-complete, and delete reminders.
- **F4.3** A reminder MAY carry optional grade metadata (points, weight, category) so completing it can feed a grade projection (see F10).
- **F4.4** Completing a reminder MUST record the completion time (used by streaks and history).
- **F4.5** Reminders MUST be filterable to "open" vs "done" and sortable by due date (open first, soonest first).
- **Acceptance:** completing a reminder updates Today, the menu bar, and any linked goal/grade projection within the same session.

### F5 — Local notifications
- **F5.1** The app MUST request notification authorization at an appropriate moment (not blindly on first launch) and degrade gracefully if denied.
- **F5.2** For each open reminder with a due date, the app MUST schedule a local notification at each `(due − leadOffset)` in the future.
- **F5.3** Because iOS/macOS cap pending local notifications at **64**, the scheduler MUST maintain a **rolling window**: clear and re-register the soonest ≤60 notifications on app launch, on data change, and (best-effort) via background refresh.
- **F5.4** Notifications SHOULD be actionable (complete / snooze) and tapping one SHOULD deep-link to the item.
- **F5.5** Scheduling MUST be idempotent (rescheduling does not create duplicates).
- **Edge cases:** Mac asleep/closed at fire time → the OS delivers on wake; the rolling window must be wide enough (≈2 weeks) that missed background refreshes don't drop near-term reminders. Reminder-timing preference (F12) shifts default lead times to the student's study time.
- **Acceptance (G3):** with the app quit, a due-soon reminder still fires.

### F6 — Today view
- **F6.1** MUST show a greeting (using the student's name if set) and a day label: full date + "No school" or "{day-type} day".
- **F6.2** MUST list today's classes (resolved via F2) in time order, each as a card with color bar, icon, name, room, and time range (tabular digits).
- **F6.3** MUST list open reminders (soonest first) with one-tap complete.
- **F6.4** Each actionable item MUST show its **payoff** when available (see F10): e.g., a grade-delta or goal-progress chip.
- **F6.5** Empty states MUST be warm, not blank ("Nothing scheduled — enjoy the breathing room", "All caught up").
- **F6.6** SHOULD surface a "you're done for today" close state when all of today's reminders are complete (the freedom payoff, G4).

### F7 — Week view
- **F7.1** MUST show the next 7 days, each with its resolved classes (or "No school").
- **F7.2** MUST visually distinguish school days from non-school days.
- **F7.3** SHOULD indicate where reminders/assessments fall in the week.

### F8 — Menu bar extra
- **F8.1** A `MenuBarExtra` MUST always be available, showing "next up" (the next class whose end is still ahead of now) and the top open reminders.
- **F8.2** MUST handle "no more classes today" and "all caught up" gracefully.
- **F8.3** SHOULD reflect the selected theme.
- **Goal:** an at-a-glance answer to "what's next?" without opening the main window.

### F9 — Gentle streaks
- **F9.1** A streak MUST count consecutive **school days** meeting the student's chosen goal (show up / finish what's due / custom days-per-week).
- **F9.2** Weekends, holidays, and breaks MUST be neutral (never break a streak).
- **F9.3** **Grace/freeze days** (configurable count per month) MUST auto-cover a missed school day before the streak breaks.
- **F9.4** A student MUST be able to mark a **day off** (sick/mental-health) with no penalty.
- **F9.5** The app MUST keep a **lifetime "days shown up"** count that never resets, and a "longest" record.
- **F9.6** Framing MUST be positive only — no red, no loss-aversion nagging; reset shows encouragement ("your best was N, let's grow a new one").
- **F9.7** Streaks (and the mascot) MUST be fully disable-able; with gamification off, the app is a clean planner and the Streak view shows an off state.
- **Acceptance (G5):** a missed Tuesday with a grace day available does not reset the streak; a missed school day with none available ends the current streak but not the lifetime count.

### F10 — Goal-based motivation & grade projection
- **F10.1** The app MUST, wherever possible, show the **real-world payoff** of completing an item, not just the item.
- **F10.2** A **pure `OutcomeEngine`** MUST provide: `projectedGrade(categories, entries)`, `impact(of task)` = projected-with-done − projected-without (the "+__"), and `goalProgress(goal, …)`.
- **F10.3** Grade math MUST be honest arithmetic from real category weights + scored entries — never invented.
- **F10.4** Projections MUST label their assumption ("if you ace it" vs "at your current average") and flag "early estimate" when sample data is thin.
- **F10.5** The app MUST NOT claim false causation; when a number cannot be computed, it MUST instead show progress toward the student's own goal.
- **F10.6** Payoff display MUST be **dial-able** (a grade-anxious student can hide projections), consistent with F12.
- **Examples:** "Turn in Biology lab (15%) → 88% → 91%." "→ 75% toward your B+ in Chemistry." "Finish these 3 → done, free evening."
- **Acceptance (G4/G9):** every grade delta shown can be reproduced by hand from the gradebook; with projections hidden, no grade numbers appear.

### F11 — Goals
- **F11.1** A `Goal` MUST support kinds: course grade, GPA, honor roll, custom; with a target value and optional linked course.
- **F11.2** Goal progress MUST be derived (from grades/streak/completion), not manually faked.
- **F11.3** A Goals view MUST show each goal, its current progress, and what remains to reach it.
- **F11.4** Tasks MUST be relatable to goals so completing them visibly advances a goal (F10.1).

### F12 — Personalization & themes
- **F12.1** Seven named themes MUST be selectable live: **Harbor (default)**, Latte, Matcha, Sakura, Dusk, Honey, Cocoa.
- **F12.2** Each theme MUST define a full token palette **including a `sidebar` tone that is darker than its content background** (G7).
- **F12.3** Per-subject color MUST be chosen from a curated, muted swatch set and always paired with icon + label.
- **F12.4** The student MUST be able to set: display name, default landing view, **gamification on/off**, reminder lead-timing / study time, and the comfort options in F13.
- **F12.5** Personalization MUST persist locally and (when signed in) sync.

### F13 — Accessibility & comfort
- **F13.1** All text MUST use Dynamic Type styles and remain readable/non-truncating at the largest sizes (wrap, don't clip).
- **F13.2** The app MUST be fully operable with VoiceOver; every control has a meaningful label; reading order matches visual order.
- **F13.3** Color MUST never be the only signal — pair with icon + text (critical for colorblind students).
- **F13.4** A **Reduce Motion** preference MUST minimize/disable animation; respect the system setting too.
- **F13.5** Comfort toggles MUST include higher contrast and a dyslexia-friendly font option.
- **F13.6** Contrast MUST meet WCAG AA (≥4.5:1 body text) in every theme, light and dark.
- **F13.7** Keyboard: primary actions MUST have shortcuts (new reminder, settings); full keyboard navigation.

### F14 — Adaptive layout / windowing
- **F14.1** The main window MUST use a three-pane `NavigationSplitView` (sidebar · content) with a sensible **minimum size** and remain usable when resized small (Split View, Stage Manager, ~320–680pt).
- **F14.2** Content MUST reflow (single column when narrow), cap line width when wide, and never require horizontal scrolling.
- **F14.3** The sidebar MUST render in the theme's darker `sidebar` tone, visually distinct from content.
- **F14.4** Safe areas / window chrome MUST be respected.

### F15 — Data, persistence & sync
- **F15.1** SwiftData MUST be the on-device source of truth; the app is fully functional offline (G8).
- **F15.2** All entities (F-areas + §6) persist locally and survive quit/relaunch.
- **F15.3** A `SyncService` protocol MUST abstract the cloud; v1 ships `LocalOnlySyncService` and a `SupabaseSyncService` (behind `#if canImport(Supabase)`).
- **F15.4** When configured, sync MUST use **Sign in with Apple** and push/pull on launch/foreground.
- **F15.5** The Postgres schema MUST enforce **Row Level Security** so each row is visible only to its owner (`auth.uid() = user_id`).
- **F15.6** Data collection MUST be minimal (no third-party ad/analytics SDKs); see N3.

### F16 — Settings
- **F16.1** A dedicated Settings scene MUST expose: name, theme, gamification on/off, streak goal + grace days, comfort toggles (reduce motion, dyslexia font, contrast), study time, and (later) account/sync.
- **F16.2** Changes MUST apply immediately and persist.

### F17 — Calendar / school-day exceptions
- **F17.1** The student MUST be able to add no-school dates (holidays/breaks) and special-schedule overrides.
- **F17.2** Exceptions MUST feed both the schedule engine (F2) and streak logic (F9) so neither punishes nor mis-rotates on those days.
- **F17.3** SHOULD support importing a school calendar (ICS) — MAY slip to v1.1 if time-constrained.

---

## 5. Non-functional requirements
- **N1 — Performance.** Schedule/grade/streak computations MUST be instant at human scale (a school year ≈ 180 days; one student's data). Lists scroll at 60fps.
- **N2 — Reliability.** No data loss on quit/crash; notification scheduling is idempotent; engines are pure and deterministic.
- **N3 — Privacy / minors.** Some freshmen are 13 → mind COPPA: minimal data, no ad SDKs, age rating set, Sign in with Apple (privacy-friendly), and (with Supabase) the developer should be able to honor deletion. Document data handling before any public release.
- **N4 — Offline.** Every core function (schedule, reminders, streaks, grades) works with no network.
- **N5 — Distribution.** App Sandbox enabled; notarized / Mac App Store compliant; bundle id set to the real one before release.
- **N6 — Maintainability.** Logic lives in pure engines (schedule/streak/outcome) separate from SwiftUI; no business logic in views.

---

## 6. Data model reference (SwiftData)
- **ScheduleConfig** — name, system, cycleLength, anchorDate, dayTypeNames[], weekendsOff, term start/end.
- **SchoolDayException** — date, isSchoolDay, label, forcedDayTypeIndex?.
- **Commitment** — name, kind, level?, teacher, room, colorHex, symbolName, notes; →many MeetingSlot, →many ReminderItem.
- **MeetingSlot** — weekday? | dayTypeIndex?, startMinutes, endMinutes, roomOverride?, →Commitment.
- **ReminderItem** — title, notes, dueDate?, isDone, completedAt?, createdAt, leadOffsetsMinutes[], →Commitment?; (+ optional grade points/weight/category — F4.3).
- **DayRecord** — date, didShowUp, tasksCompleted, tasksDue, markedDayOff, usedFreeze.
- **AppSettings** — name, theme, gamification, mascot, reduceMotion, dyslexiaFont, highContrast, defaultView, study time, streak goal + custom days/week, freezes/month.
- **Goal** (to add) — kind, target, linkedCourse?, derived progress.
- **GradeCategory / GradeEntry** (to add) — per-course weighted categories; scored assignments (points earned/possible, category, optional link to the ReminderItem).

## 7. Engine contracts (pure, testable)
- **ScheduleEngine.resolve(date, spec, exceptions, calendar) → DayTypeResolution** — built, verified.
- **ScheduleEngine.isSchoolDay(...) → Bool** — built.
- **StreakEngine.compute(outcomes, spec, exceptions, asOf, freezesAvailable, calendar) → StreakResult** — built.
- **OutcomeEngine.projectedGrade / impact(of:) / goalProgress(...)** — **to build** (F10). Assumptions are explicit parameters; emits a confidence flag; never returns a fabricated value.

---

## 8. Definition of done (v1 acceptance)
v1 is "done" when all are true:
- [ ] **G1** Fresh install → real schedule (incl. A/B) → populated Today, offline, ≤ ~5 min.
- [x] **G2** Schedule engine resolves weekly/A-B/cycle + weekends + holiday-shift correctly (unit-tested).
- [ ] **G3** A reminder fires as a local notification with the app quit; complete/snooze works; rolling window respected.
- [ ] **G4** Every class/reminder/goal surface shows a real payoff (grade delta / goal progress / streak / done-free-time); no fabricated numbers.
- [ ] **G5** Streaks: grace days, day-off, lifetime count, positive-only framing, fully optional — verified.
- [ ] **G6** VoiceOver-operable; Dynamic Type at max doesn't clip; no color-only meaning; reduce-motion honored.
- [x] **G7** Sidebar darker than content; window usable when resized small. (Sidebar done; small-window pass pending.)
- [ ] **G8** Fully offline; Supabase + Sign in with Apple sync; RLS enforced.
- [ ] **G9** Local-first persistence verified across quit/relaunch; projections reproducible by hand.
- [ ] **G10** Builds clean (done), sandboxed, App-Store-ready; engines unit-tested in a test target.

## 9. Explicitly out of scope for v1 (deferred)
- D1 Rotating-drop schedules; D2 full gradebook / GPA-everywhere / transcript; D3 server push & parent/teacher dashboard; D4 friend comparison / leaderboards; D5 predictive study-outcome ranges; D6 natural-language quick entry; D7 iOS/iPad/web; D8 custom user-made themes & alternate dock icons; D9 widgets.
- **D10 Groups** — the **headline v2.0 feature**: private invite-by-code groups; role hierarchy (Owner / Organizer / Member / Viewer); per-group access levels; group chat; meeting organization via shared free/busy; shared & suggested reminders; group calendar. Students create many groups to run clubs, classes, teams, friend groups, family.
- **D11 Organizers (v3.0)** — organizers push reminders directly into members' apps (opt-in, reviewable, server push/APNs).
- **D12** Cross-user messaging & meeting scheduling (the interactive layer powering D10/D11). All of D10–D12 require a minors'-safety + consent + moderation pass, and lean on the Supabase backend (cross-user + RLS + real-time) chosen in v1.

## 10. Decisions (resolved 2026-06-08)
- O1 Default streak unit → **finished what's due** (`AppSettings.streakGoal = .finishDue`). ✅ done.
- O2 Onboarding → **both**: a cute first-run welcome page offering guided setup *and* a quick "add sample week", plus add/edit anytime. ✅ welcome page + add/edit done; deeper guided schedule-setup flow pending.
- O3 Grade-projection chips → **show both** "if you ace it" and "at your current average". ⏳ pending OutcomeEngine.
- O4 ICS calendar import → **in v1**. ⏳ pending.
- O5 Supabase → **wired in the v1 release** (not a fast-follow). ⏳ pending package add + auth.
