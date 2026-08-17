# Setup

## Run it now (no backend, no dependencies)

1. Open `Meeter.xcodeproj` in Xcode 16 or later.
2. Select the `Meeter` scheme and a "My Mac" run destination.
3. If Xcode complains about signing, pick your Apple ID team under Signing & Capabilities, or set Signing to "Sign to Run Locally".
4. Run. Open the **Subjects** tab and click **Add sample week** to see the schedule, Today view, and MenuBarExtra populate.

The app uses SwiftData locally, so everything persists with no account and works fully offline.

## Command-line compile check

```
xcodebuild -project "Meeter.xcodeproj" -target Meeter -configuration Debug build CODE_SIGNING_ALLOWED=NO
```

## Add notifications capability (when wiring reminders)

Signing & Capabilities → + Capability:
- App Sandbox (required for Mac App Store). Enable Outgoing Connections (Client) for Supabase later.
- User Notifications work via the framework; no special capability, but the app must be a real bundle (it is).

## Add Supabase later

1. File → Add Package Dependencies → `https://github.com/supabase/supabase-swift`.
2. Add the `Supabase` product to the `Meeter` target.
3. `Sources/Sync/SyncService.swift` already contains a `SupabaseSyncService` guarded by `#if canImport(Supabase)`; it activates once the package is present.
4. Add the **Sign in with Apple** capability.
5. In your Supabase project, run `supabase/schema.sql` in the SQL editor to create tables + Row Level Security.
6. Store your Supabase URL + anon key (do not commit secrets; use a config not checked in, or Xcode build settings).

## Add a unit-test target (recommended)

The schedule rotation math is the riskiest logic and is written as a pure function for exactly this reason.

1. File → New → Target → Unit Testing Bundle, name `MeeterTests`.
2. Add `MeeterTests/ScheduleEngineTests.swift` to that target.
3. Test → run.

## Notes

- Deployment target is macOS 14 (SwiftData + MenuBarExtra).
- Swift language version is set to 5 for the scaffold to keep concurrency simple; can move to Swift 6 later.
- Bundle id placeholder is `com.example.Meeter` — change it to yours before distributing.
