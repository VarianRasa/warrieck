# Warrieck Complete Package Tasks

- [x] Task 1: Build the shared timestamp-driven timer domain engine
  - Acceptance: Valid AMRAP, FOR TIME, TABATA, and EMOM plans validate and produce deterministic state/transitions; pause/resume/reset/finish/background catch-up are covered.
  - Verify: `flutter test test/timer_engine_test.dart`
  - Files: `lib/timer/`, `test/timer_engine_test.dart`

- [x] Task 2: Evolve WorkoutHistory with backward-compatible status and snapshots
  - Acceptance: Legacy JSON remains readable; new history captures status, snapshot metadata, actual duration, rounds, score, exercises, notes, and performance.
  - Verify: `flutter test test/workout_history_test.dart`
  - Files: `lib/models/workout_history.dart`, `lib/providers/workout_history_provider.dart`, `test/workout_history_test.dart`

- [x] Task 3: Add versioned backup/export/restore service
  - Acceptance: Envelope validation completes before mutation; local replacement is atomic and rolls back on failure; export includes all supported local data.
  - Verify: `flutter test test/backup_service_test.dart`
  - Files: `lib/services/backup_service.dart`, local data store seam, `test/backup_service_test.dart`

- [x] Task 4: Add timer session controller with lifecycle/session persistence
  - Acceptance: Controller owns Flutter ticker/lifecycle integration while engine remains pure; completion emits once and state restores after background/process restart.
  - Verify: `flutter test test/timer_controller_test.dart`
  - Files: `lib/timer/timer_session_controller.dart`, adapters, tests

- [x] Task 5: Integrate the shared engine into custom workout timer
  - Acceptance: Configured fields are honored; manual finish/confirmation/summary work; history save is awaited.
  - Verify: targeted widget tests plus `flutter test`
  - Files: `lib/screens/workout_timer_screen.dart`, `lib/widgets/timer_controls.dart`, completion widgets, tests

- [x] Task 6: Integrate standalone AMRAP/FOR TIME/TABATA/EMOM screens
  - Acceptance: All modes share exact timestamp behavior and recover from background; no-cap FOR TIME exposes Finish; plans are immutable while running.
  - Verify: mode widget tests and Android/Web smoke tests
  - Files: four setup screens, shared timer adapters/widgets, tests

- [x] Task 7: Fix workout edit preservation and input validation
  - Acceptance: Timing fields survive edits; invalid numeric values are rejected; UUIDs are used for new workouts; timed exercise duration is validated.
  - Verify: focused form/model tests and `flutter analyze`
  - Files: `lib/screens/add_workout_screen.dart`, `lib/screens/add_exercise_screen.dart`, `lib/providers/workout_provider.dart`, tests

- [x] Task 8: Add retention features and statistics
  - Acceptance: History filters/search/export entry point, streak/session/active-time/personal-best stats, favorite/recent/duplicate flows work with legacy/orphan entries.
  - Verify: statistics tests and widget smoke tests
  - Files: history/workout screens and providers, statistics service/tests

- [x] Task 9: Wire export/restore UI in Settings and History
  - Acceptance: Users can export JSON/history data; restore has confirmation and error reporting; Web/native capability differences are explicit.
  - Verify: service/widget tests, Android/Web manual checks
  - Files: Settings/history screens, backup service, transfer helper, optional `pubspec.yaml`

- [x] Task 10: Harden local notifications and deep links
  - Acceptance: Permission/status UX is accurate; payloads are validated; tap/actions route through GoRouter; unsupported platforms report limitations.
  - Verify: notification tests and Android manual test
  - Files: `lib/services/notification_service.dart`, `lib/main.dart`, Settings screen, tests

- [x] Task 11: Add reactive Firebase sync status and safe retry
  - Acceptance: UI distinguishes local-only/syncing/synced/error; backend remains optional; account switching is not exposed before data scoping/linking exists.
  - Verify: backend/provider tests and configured/unconfigured Android smoke tests
  - Files: backend, sync provider, data providers, Settings screen, docs/tests

## Checkpoints
- [x] Foundation checkpoint: Tasks 1-4 complete; domain/controller tests and `flutter analyze` pass.
- [x] Core timer checkpoint: Tasks 5-6 complete; all timer modes pass tests and manual smoke tests.
- [x] Data/retention checkpoint: Tasks 7-8 complete; history and edit integrity verified.
- [x] Transfer/notifications checkpoint: Tasks 9-10 complete; local-first export/restore and notification routing verified.
- [x] Release checkpoint: Task 11 complete; `flutter test`, `flutter analyze`, `flutter build apk --debug`, and `flutter build web` pass.

## Audit follow-up
- [x] Audit local data integrity, notification guards, retention deletion cleanup, backup validation, and Firebase project configuration.
- [x] Reconcile supported Firebase collections during manual sync and clear only the pending operations that were successfully applied.
- [x] Re-run analyzer, full tests, Android debug build, Web release build, Hosting deployment, and live route checks.
- [x] Upgrade Gradle to 8.14, AGP to 8.12.1, Kotlin to 2.2.20, and Java/Kotlin target to 17; Android debug build passes.
- [x] Retain focused coverage for backup restore validation, timer state recovery, notification routing, and sync state. Live platform interaction remains a separate smoke-check requirement.
- [x] Keep workout reordering deferred; ordering and geolocation remain outside committed product scope.
- [x] Enable Firebase Web only with official FlutterFire-generated options for the registered `warrieck` app; local fallback remains on initialization/auth failures.

## Final verification
- [x] Authoritative record timestamps, deterministic conflict handling, settings sync metadata, and tombstone-safe reconciliation implemented.
- [x] Focused backup, history, and sync queue tests added; `flutter analyze --no-pub` passes.
- [x] Full `flutter test --no-pub` passes.
- [x] `flutter build apk --debug --no-pub` passes with Gradle 8.14, AGP 8.12.1, Kotlin 2.2.20, and Java/Kotlin target 17.
- [x] `flutter build web --no-pub --release` passes.
- [x] Firebase Hosting redeployed after Web options were wired; live route checks return HTTP 200.
- [x] Firestore rules deployment completed successfully; Firebase Web configuration matches the registered project's Web SDK config.
- [x] Live Settings > Coba lagi smoke test reports `Tersinkron`, updates last-sync time, and records successful Firestore Listen/Write requests (HTTP 200), with zero console errors.
- [x] Verified the exact test workout via Firestore REST API authenticated with the live app's anonymous Firebase ID token; document fields and server timestamps matched.
- [x] Deleted the earlier exact test workout via the app and confirmed HTTP 404 with local queues empty; the separate cross-session test workout was deleted via Firebase CLI credentials and independently confirmed HTTP 404.
- [x] Verify cross-session sync using independent browser contexts authenticated as the same Firebase UID. The second context initially received a different anonymous UID; its Firebase Web Auth IndexedDB state was transferred from the first context in an isolated Playwright test harness, then local app storage was cleared before reload. A uniquely named disposable workout was created in context one (Firestore HTTP 200), explicitly synced in context two, and read back from both its local `SharedPreferences` mirror and the exact Firestore document under the identical UID. The exact disposable Firestore document was deleted afterward with Firebase CLI credentials. Anonymous Auth state transfer was test-only and did not modify the production sign-in flow.
- [x] Re-run `flutter analyze --no-pub`, `flutter test --no-pub`, `flutter build apk --debug --no-pub`, and `flutter build web --no-pub --release` after cross-session validation; all passed.
- [x] Defer native iOS Firebase build/tests from the current scope per user direction. The official iOS Firebase registration/configuration is present; no claim of native build/runtime verification.
- [x] Audit Firebase platform configuration, iOS bundle identifier, sync UI flow, and verification gaps (previously task #25).
- [x] Confirm iOS target bundle identifier is `com.example.warrieck` in `ios/Runner.xcodeproj/project.pbxproj`.
- [x] Register the official Firebase iOS app for bundle ID `com.example.warrieck`, generate FlutterFire options, and route iOS initialization through those options.
- [x] Mark native iOS build, anonymous Auth, Firestore sync, and notification runtime validation as intentionally deferred from the current scope per user direction; revisit when iOS/macOS support is requested.
