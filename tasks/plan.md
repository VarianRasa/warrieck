# Implementation Plan: Warrieck Complete Workout Package

## Overview
Build a production-ready, local-first workout experience around one timestamp-driven timer engine. The package covers reliable AMRAP, FOR TIME, TABATA, and EMOM sessions; accurate completion history; retention features; validated export/backup/restore; local reminders; and optional Firebase synchronization without blocking offline use.

The implementation is staged so the core timer and data integrity land before retention polish or account features. Existing Firebase remains optional. No credentials, Firebase Web configuration, or permanent-account behavior will be invented.

## Assumptions and boundaries
- Android and Web remain supported. Platform-specific features degrade cleanly on Web.
- `SharedPreferences` remains the local source of truth and offline fallback.
- Existing anonymous Firebase sync remains supported where configured; permanent email/account linking is a later opt-in slice, not a prerequisite for local use.
- The existing EMOM UI stores an arbitrary interval duration. Initial compatibility treats that value as the EMOM period; UI copy will avoid claiming a 60-second period when it is not configured as one.
- Standalone timer history uses a synthetic workout snapshot/reference so it is not silently lost just because no saved `Workout` exists.
- Restore is local replacement after explicit confirmation. Cloud deletion/replacement is not implicit; sync reconciliation is handled separately and never deletes remote records merely because a backup omits them.

## Architecture decisions
1. **One pure timer domain module.** Plans, validation, immutable state, timestamp projection, transitions, pause/resume, finish, and background recovery live outside Flutter widgets.
2. **Injected clock and session store.** The controller/ticker is Flutter-specific; the engine has no `BuildContext`, audio, wakelock, persistence, or dialogs.
3. **Versioned history schema with backward-compatible parsing.** New fields are optional on read and explicit on write. Legacy entries remain readable.
4. **Versioned transfer envelope.** Backup validation happens before any storage mutation. JSON export works on every platform; share/download uses `share_plus` where available.
5. **Explicit sync status.** Backend failures remain non-fatal but become observable in UI; local writes complete before remote writes. When a backend is available, synchronization fetches all supported collections, applies pending local writes/deletes, and reconciles them back to local storage.
6. **Stable IDs and immutable snapshots.** New workouts use UUIDs. History records retain workout name/type/settings snapshots so renamed/deleted workouts do not corrupt past results.
7. **GoRouter-only notification navigation.** Notification payloads are structured, sanitized, and route through the existing router instead of raw `Navigator.pushNamed`.

## Dependency order

### Phase 1: Domain foundation and data contracts
- Timer plan/state/event types and validation.
- Timestamp-driven engine with fake-clock tests.
- History model evolution and migration tests.
- Backup envelope/validation/serialization tests.

### Checkpoint: Foundation
- Pure domain tests pass.
- Legacy history and saved-timer JSON still parse.
- `flutter analyze` passes.

### Phase 2: Reliable timer vertical slice
- Timer controller with lifecycle/ticker/session persistence.
- Shared `TimerControls` with Finish support.
- Custom workout timer integration first, including completion summary and awaited history writes.
- Standalone setup screens migrated to the same controller/engine.
- Audio cue, vibration, wakelock, reset/exit confirmation, and background recovery.

### Checkpoint: Core timer
- AMRAP, FOR TIME, TABATA, and EMOM engine tests pass.
- Widget tests cover start/pause/resume/reset/finish and completion.
- Manual Android and Web smoke checks complete.

### Phase 3: Accurate history and retention
- History status/score/performance fields and snapshots.
- Completion summary with edit notes and metrics.
- History filters/search, favorite/recent/duplicate workout actions, and personal-best/statistics calculations.
- Fix workout edit preservation and validation.

### Checkpoint: Retention
- Completed and abandoned sessions are distinguishable.
- History remains accurate after workout rename/delete.
- Edit round/work/rest/interval settings preserves values.

### Phase 4: Transfer and notifications
- Export current data/history as versioned JSON (and history CSV where useful).
- Local backup/restore file flow with confirmation, validation, atomic local replacement, and rollback on failure.
- Settings data-management UI.
- Notification permission/status UX, stable reminder scheduling, structured deep links, and platform fallback messaging.

### Checkpoint: Transfer
- Exported data round-trips through restore without losing records.
- Malformed/unsupported backups do not mutate storage.
- Notification tap and start action route correctly on Android; Web explains limitations.

### Phase 5: Firebase sync hardening
- Reactive backend/sync status provider.
- Retry/manual sync feedback and queued-operation visibility.
- User-scoped local storage migration guard before adding permanent account controls.
- Conflict metadata and deterministic merge policy.
- Reconcile workouts, saved timers, history, and supported settings bidirectionally during manual sync; pending local IDs remain authoritative for that operation. Records use optional `updatedAt` metadata with deterministic newer-record precedence and tombstone filtering.
- Wire Web Firebase only from the officially generated FlutterFire options for the registered Web app; retain local fallback when initialization/authentication fails.

### Checkpoint: Complete
- `flutter test`, `flutter analyze`, and debug Android/Web builds pass.
- Local-first behavior works with Firebase unavailable.
- Hosting deployment, interactive Web sync flows, and same-UID cross-session Firestore workout readback are verified. Android debug and Web release builds passed after sync hardening and Firebase Web configuration. Native iOS/macOS validation is explicitly deferred from the current scope per user direction; iOS Firebase registration/configuration is present, but native execution is not claimed.
- Security review and code-quality review complete.

## Detailed tasks

### Task 1: Timer domain engine
**Acceptance:** Valid plans compile; invalid zero/negative plans throw a typed validation error; `start`, `pause`, `resume`, `reset`, `finish`, and timestamp-based `advance` produce deterministic states and ordered events for every mode.
**Verify:** `flutter test test/timer_engine_test.dart`.
**Files likely touched:** `lib/timer/` new domain files, `test/timer_engine_test.dart`.
**Dependencies:** None.

### Task 2: History contract and migration
**Acceptance:** History supports status, workout snapshot/name/type, actual duration, rounds, score, completed exercises, notes, and performance; old JSON parses with safe defaults; writes are stable.
**Verify:** `flutter test test/workout_history_test.dart`.
**Files likely touched:** `lib/models/workout_history.dart`, `lib/providers/workout_history_provider.dart`, `test/workout_history_test.dart`.
**Dependencies:** Task 1 only for shared status names if reused.

### Task 3: Backup/restore service
**Acceptance:** A versioned envelope exports workouts, saved timers, history, supported settings, and metadata; validation rejects malformed/unsupported input before mutation; restore replaces local data atomically with rollback.
**Verify:** `flutter test test/backup_service_test.dart`.
**Files likely touched:** `lib/services/backup_service.dart`, `lib/services/local_data_store.dart` (if needed), `test/backup_service_test.dart`.
**Dependencies:** Task 2.

### Task 4: Timer controller and lifecycle persistence
**Acceptance:** Flutter controller drives redraw ticks from engine state, persists start/pause/resume/reset/completion, reconciles timestamps on resume, emits completion once, and exposes state to widgets.
**Verify:** controller unit tests with fake store/clock; `flutter test test/timer_controller_test.dart`.
**Files likely touched:** `lib/timer/timer_session_controller.dart`, lifecycle/store adapters, tests.
**Dependencies:** Task 1.

### Task 5: Custom workout timer integration
**Acceptance:** Saved workouts use configured duration/rounds/work/rest/interval fields; completion is exact; manual finish works; history write is awaited; summary dialog shows actual result; reset/exit require confirmation when progress exists.
**Verify:** targeted timer widget tests and manual custom-workout smoke test.
**Files likely touched:** `lib/screens/workout_timer_screen.dart`, `lib/widgets/timer_controls.dart`, completion widgets, tests.
**Dependencies:** Tasks 1, 2, 4.

### Task 6: Standalone timer integration
**Acceptance:** AMRAP, FOR TIME, TABATA, and EMOM setup screens use the shared engine; saved plan values are immutable during a session; no-cap FOR TIME has Finish; all four paths recover from background and dispose resources.
**Verify:** mode widget tests; `flutter test`; Android/Web smoke test.
**Files likely touched:** four setup screens, shared timer widgets/controller adapters, tests.
**Dependencies:** Tasks 1 and 4.

### Task 7: Workout editing and input validation
**Acceptance:** Existing `rounds`, `workTime`, `restTime`, `intervalTime`, transition, and rest values survive edit; numeric fields reject invalid/negative/out-of-range values; new IDs use UUID; timed exercises validate positive duration.
**Verify:** model/form tests and `flutter analyze`.
**Files likely touched:** `lib/screens/add_workout_screen.dart`, `lib/screens/add_exercise_screen.dart`, `lib/providers/workout_provider.dart`, tests.
**Dependencies:** Task 2.

### Task 8: Retention and analytics slice
**Acceptance:** History screen supports meaningful filters/search/export entry point; completion metrics calculate sessions, active time, streak, and personal best without crashing on legacy/orphan records; duplicate/favorite/recent actions preserve IDs correctly.
**Verify:** pure statistics tests plus widget smoke tests.
**Files likely touched:** history screen/provider, workout list/provider/model as needed, new statistics service/tests.
**Dependencies:** Tasks 2, 5, 6, 7.

### Task 9: Export/restore UI
**Acceptance:** Settings can export a sanitized JSON backup; history can export history data; restore requires confirmation and reports validation errors; Web has a browser-compatible download/import path or a clearly labeled unsupported state.
**Verify:** service tests, widget tests, Android/Web manual checks.
**Files likely touched:** Settings/history screens, backup service, platform transfer helper, `pubspec.yaml` only if an import dependency is justified.
**Dependencies:** Task 3.

### Task 10: Notification hardening
**Acceptance:** Permission/status is visible; reminder scheduling uses one stable path; notification payloads contain only validated route data; tap/action uses GoRouter and does not expose arbitrary navigation; unsupported platforms show a clear fallback.
**Verify:** notification service tests with fakes and Android manual check.
**Files likely touched:** `lib/services/notification_service.dart`, `lib/main.dart`, settings screen, tests.
**Dependencies:** Tasks 5 and 9 are not hard dependencies, but structured navigation should land before account UI.

### Task 11: Reactive Firebase sync status
**Acceptance:** UI distinguishes local-only, syncing, synced, and error/queued states; retry is available; backend remains optional; no sign-out/account switch is exposed before local user-scope migration is defined.
**Verify:** backend/provider tests with unavailable backend; Android configured/unconfigured smoke test.
**Files likely touched:** backend service, sync status provider, data providers, Settings screen, tests/docs.
**Dependencies:** Tasks 2, 3, 9, 10.

## Final follow-up status
- [x] Upgrade Android toolchain to Gradle 8.14, AGP 8.12.1, Kotlin 2.2.20, and Java/Kotlin target 17.
- [x] Audit Firebase platform configuration, iOS bundle identifier, sync UI flow, and verification gaps (previously tracked as task #25).
- [x] Confirm iOS target bundle identifier is `com.example.warrieck` in `ios/Runner.xcodeproj/project.pbxproj`.
- [x] Generate Firebase Web and iOS options through FlutterFire CLI for registered official Firebase apps; no credentials were invented.
- [x] Deploy Firestore rules and latest Web build to Firebase Hosting; all documented routes return HTTP 200.
- [x] Run `flutter analyze --no-pub`, `flutter test --no-pub`, Android debug build, and Web release build.
- [x] Verify live Web anonymous sign-in in browser with zero JavaScript console errors on the root route.
- [x] Exercise the live Settings > Coba lagi flow. Settings UI reported `Tersinkron` with a new last-sync timestamp; browser network recorded successful Firestore Listen and Write requests (HTTP 200) with no console errors.
- [x] Create a uniquely named disposable workout and verify its exact Firestore document through the authenticated Firestore REST API using the live browser's own anonymous Firebase ID token; confirmed the UID-scoped document fields and server create/update timestamps (HTTP 200).
- [x] Delete disposable workouts and verify exact Firestore document paths return HTTP 404. The original live smoke test deleted through the app with local queues clear; the isolated cross-session test removed its exact test document with Firebase CLI credentials and verified 404.
- [x] Verify cross-session sync using independent browser contexts authenticated as the same Firebase UID. A test-only Playwright harness transferred Firebase Web Auth IndexedDB state to preserve the first context's anonymous UID, cleared app-local storage in the second context, and verified that a uniquely named workout was synchronized and read back under the identical UID. The exact disposable Firestore document was removed afterward; production sign-in behavior was unchanged.
- [x] Re-run `flutter analyze --no-pub`, all Flutter tests, `flutter build apk --debug --no-pub`, and `flutter build web --no-pub --release` successfully after iOS option integration.
- [x] Defer native iOS build/Auth/Firestore smoke tests from the current scope per user direction. iOS Firebase configuration is registered; native execution remains unverified and must not be represented as tested.
- [x] Register Firebase iOS app for the existing `com.example.warrieck` bundle identifier and generate its configuration using FlutterFire CLI; enable iOS in the backend platform gate.
- [x] Record native iOS Auth/Firestore and notification validation as intentionally deferred from the current scope per user direction; revisit only when iOS/macOS support is requested.

## Risk register
| Risk | Impact | Mitigation |
|---|---|---|
| Migrating four setup screens causes behavior regressions | High | Land pure engine first; migrate one vertical path at a time; retain mode-specific widget tests. |
| Legacy dynamic saved-timer data is malformed | High | Central codec with normalization and validation; never assign dynamic values directly to `int` state. |
| Restore can destroy local data | High | Validate entire envelope before write; explicit confirmation; write temp keys and rollback on failure. |
| Firebase anonymous identity is not durable | High | Keep local-first; do not add sign-out/account switching until linking/migration is implemented. |
| Remote/local merge overwrites newer data | High | Add update metadata and deterministic conflict policy; surface sync status. |
| Web lacks native notifications/files/Firebase options | Medium | Feature detection and explicit UI fallback; do not fake success. |
| Existing notification callbacks use incompatible navigation | Medium | Replace with router-aware callback/payload handling and tests. |
| Scope becomes too broad for one change | Medium | Execute tasks sequentially with checkpoints; do not combine account linking with core timer delivery. |

## Verification commands
- `flutter analyze`
- `flutter test`
- `flutter test test/timer_engine_test.dart`
- `flutter test test/workout_history_test.dart`
- `flutter test test/backup_service_test.dart`
- `flutter build apk --debug`
- `flutter build web`

## Open questions for implementation review
1. Should final TABATA rest remain included for compatibility, or should completion occur immediately after the final work interval?
2. Should a manual finish of a capped FOR TIME session be marked `completed` or `finishedEarly` in history?
3. Should standalone timer sessions appear in the same history list as saved workouts, or in a separate timer-history section?
4. Is a file-picker dependency acceptable for native restore, or should restore be JSON text paste plus Web upload first?
5. Should Firebase remain anonymous-only in this release, with sync status/retry but no permanent account UI?
