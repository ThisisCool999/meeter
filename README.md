<div align="center">

<img src="docs/icon.png" alt="Meeter app icon" width="128" height="128" />

# Meeter

**A calm, cozy planner for high schoolers — built natively for macOS.**

Meeter helps a rising freshman make the jump from one teacher and a simple routine
to many classes, rotating schedules, deadlines, and after-school commitments —
without adding pressure.

[![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-blue)](https://www.apple.com/macos)
[![Swift](https://img.shields.io/badge/Swift-SwiftUI%20%2B%20SwiftData-orange)](https://developer.apple.com/xcode/swiftui/)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Offline first](https://img.shields.io/badge/offline-first-brightgreen)](#privacy--offline)

</div>

---

## What is Meeter?

Most planner apps are cold checklists. Meeter is the opposite: a warm, low-stress
home for your whole school life. It knows your real schedule (including A/B and
rotating-day systems), reminds you at the right time, and — the core idea — always
shows you *what you'll gain* by doing something, not just the chore.

It's **offline-first**: everything works with no account and no internet. An optional
cloud backend (Supabase) unlocks the social **Groups** features when you configure it.

> **Platform note:** Meeter is a **native macOS app** (macOS 14 Sonoma or later).
> It is intentionally *not* an iPhone/iPad app.

## Features

### 📅 Schedule that matches your real school
- **Weekly**, **A/B rotation**, and **N-day cycle** systems, plus custom day-type names ("Blue/Gold", "Day 1–6").
- Rotation counts by *school day* and automatically skips weekends and holidays.
- Import your school calendar from an **`.ics`** file, or add no-school days by hand.
- **Today** and **Week** views show exactly which classes meet and when.

### ✅ Reminders that actually remind you
- Local notifications fire on time **even when the app is closed**.
- Per-class lead reminders, one-off to-dos, mark-done from anywhere.
- **Project planner** breaks a big assignment + due date into staggered sub-tasks.

### 🎯 Motivation through real outcomes
- Every task can show its **payoff**: a computed grade change, GPA impact, goal progress, or simply *"finish these and your evening is free."*
- **Honest by design** — every grade/GPA number is real arithmetic from your own gradebook. Projections label their assumptions ("if you ace it" vs. "at your current average") and never fabricate a result.
- Lightweight **gradebook** (weighted categories) + **GPA & transcript outlook** (4.0 scale, Honors/AP/IB weighting, credit-weighted).
- **Assessment-conflict radar** flags days with two or more tests.

### 🌱 Gentle streaks (fully optional)
- Celebrates consistency without guilt: school-calendar aware, grace/freeze days, sick-day marking, a lifetime "days shown up" count that never resets.
- Positive framing only — no red, no nagging. Turn gamification off entirely and it's a clean planner.

### 👥 Groups — run every club, team, and class
- Create private, **invite-by-code** groups for clubs, classes, teams, friend groups, or family.
- Roles (Owner / Organizer / Member / Viewer), group **chat**, shared events, and a group calendar.
- **Shared free-times:** the app reads members' schedules to suggest *"when everyone's free."*
- Leader-assigned **group grades**.
- *(Cross-user sync requires the optional Supabase backend; without it, Groups run locally on your Mac.)*

### 🎨 Personal & accessible
- Seven cozy themes (warm **Latte** default), per-subject color **+ icon + label** (never color alone).
- Full **VoiceOver** support, **Dynamic Type**, **Reduce Motion**, higher-contrast and easier-reading options.
- Adapts from a wide three-pane layout down to small Split View / Stage Manager windows.

## Download & run (no Xcode needed)

1. Grab the latest `Meeter-<version>-macOS.zip` from the [**Releases**](../../releases) page and unzip it.
2. Move **Meeter.app** to your **Applications** folder.
3. The app is **not signed with an Apple Developer certificate**, so macOS Gatekeeper will
   warn you the first time. To open it:
   - **Right-click** (or Control-click) **Meeter.app → Open**, then confirm **Open** in the dialog. You only do this once.
   - If macOS says the app "is damaged" or "can't be opened," clear the download quarantine flag in Terminal:
     ```bash
     xattr -dr com.apple.quarantine /Applications/Meeter.app
     ```

> Meeter stores all its data locally on your Mac and works completely offline.

## Build from source

Requirements: **Xcode 16+** on **macOS 14+**.

```bash
git clone https://github.com/ThisisCool999/Meeter.git
cd Meeter

# Required first step: the Xcode project references this config file.
# Copying the template (with empty values) is enough — the app runs local-only.
cp Secrets.example.xcconfig Secrets.xcconfig

open Meeter.xcodeproj
```

Select the **Meeter** scheme and a **My Mac** destination, then Run (⌘R). If Xcode
complains about signing, pick your Apple ID team under *Signing & Capabilities*, or set
signing to **Sign to Run Locally**.

Command-line build & test:

```bash
# Build
xcodebuild -project Meeter.xcodeproj -scheme Meeter -destination 'platform=macOS' build

# Run the unit tests (pure engines: schedule, streak, grades, GPA, conflicts, ICS, availability)
xcodebuild test -scheme Meeter -destination 'platform=macOS'
```

See [SETUP.md](SETUP.md) for more detail.

### Optional: enable the cloud backend (Groups sync)

Meeter runs fully offline with no setup. To turn on cross-user Groups sync, add a
[Supabase](https://supabase.com) project:

1. Fill in your project values in the two config files (create the plist from its template):
   ```bash
   # Secrets.xcconfig already exists from the build step — just fill in SUPABASE_REF + anon key.
   cp Supabase.example.plist Meeter/Supabase.plist   # same two values, for runtime
   ```
   Both files are git-ignored — your keys never get committed. Use only the **anon / publishable** key, never the service_role/secret key.
2. Add the [`supabase-swift`](https://github.com/supabase/supabase-swift) package to the Meeter target.
3. Run `supabase/schema.sql` in your project's SQL editor to create the tables and Row-Level-Security policies.

If `Meeter/Supabase.plist` is absent, the app simply runs in local-only mode.

## Architecture

Meeter keeps its risky logic in small, dependency-free **pure engines** (value-type in,
value-type out) so the tricky math is unit-tested and can't lie:

| Engine | Responsibility |
|---|---|
| `ScheduleEngine` | date → is-school-day + day-type, across weekly / A·B / N-day cycles |
| `OutcomeEngine` | honest weighted grade projection + per-task impact |
| `GPAEngine` | percent → 4.0 points/letter; weighted + credit-weighted GPA |
| `StreakEngine` | gentle streak with grace/freeze days and a never-resetting lifetime count |
| `ConflictDetector` | days carrying two or more assessments |
| `ICSParser` | `.ics` calendar → no-school days |
| `AvailabilityGrid` | weekly free/busy grid + "when everyone's free" intersection |

Each engine has a thin **planner/adapter** that turns SwiftData models into its inputs —
engines stay pure; all model access lives in the planners. The UI is SwiftUI with a single
central sheet router, and **SwiftData** is the on-device source of truth.

## Roadmap

- **v2.0 — Groups** as the social headline: full cross-user chat, meeting scheduling from shared free/busy, suggested & shared reminders. *(Data model is in place; cross-user sync lands with Supabase.)*
- **v3.0 — Organizers** can push reminders directly into members' apps (opt-in, reviewable) via server push.

See [PLAN.md](PLAN.md) and [V1_SPEC.md](V1_SPEC.md) for the full product vision and the
precise v1 functional spec.

## Privacy & offline

Meeter is built for students, some of whom are minors. It is **offline-first**, collects no
analytics, and keeps your data on your device. Cloud sync is opt-in, uses Sign in with Apple,
and enforces per-user Row-Level Security so members can't see each other's private data.

## License

Released under the [MIT License](LICENSE).
