# Agent guide

## Project overview

Warrieck is a Flutter workout timer. The app uses Riverpod providers, GoRouter routes, local SharedPreferences storage, and optional Firebase Auth/Firestore synchronization. Firebase failures must not prevent the local-first app from starting. Main application entry and routes are in `lib/main.dart`; app screens are in `lib/screens/`; models, state, services, and timer logic are in the corresponding `lib/` subdirectories.

## Prerequisites and setup

- Install the Flutter SDK compatible with the Dart constraint `^3.8.0` in `pubspec.yaml` and a supported platform toolchain.
- From the repository root, run `flutter pub get`.
- For browser QA, install and use Chrome. No interactive sign-in is needed. When Firebase is unavailable, the app should continue with local storage. If the checked-in Firebase configuration is available, app startup initializes Firebase and attempts anonymous authentication, which contacts the configured Firebase project; use a disposable Firebase project or an isolated test setup when remote side effects are not acceptable.
- Native Android/iOS builds need their platform toolchains. See `FIREBASE_SETUP.md` for Firebase platform setup and its verification limits. Do not deploy Firebase rules or Hosting as part of local development.

## Common commands

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool
dart run tool/check_source_limits.dart
dart run tool/check_complexity.dart
dart run tool/check_agent_docs.dart
flutter analyze
flutter test --concurrency=4
flutter run -d chrome
flutter build web --release --no-pub --no-web-resources-cdn
```

Run a focused test with `flutter test test/<file>_test.dart`. For a local debug Android build, use `flutter build apk --debug` when the Android SDK is installed.

## Interactive browser QA

1. Run `flutter pub get`.
2. Start the app with `flutter run -d chrome` and open the printed local URL.
3. Confirm the `Warrieck` home screen loads. Firebase is optional; do not enter production credentials.
4. Select **Add**, enter a unique `Workout Name` and a description, add an exercise with **Add Exercise**, then select **Save Workout**.
5. Confirm the new workout appears on the home screen. Reload the page and confirm the workout remains in the same browser's local storage.
6. Delete the temporary workout after the check. Use an isolated browser profile if preserving local app data matters.

If browser automation is available, follow the same flow in a fresh profile and inspect the visible page and console. Do not read or export browser storage, authentication state, or tokens.

## Conventions

- Use `lowerCamelCase` for variables, parameters, and methods; `UpperCamelCase` for types; and `lowerCamelCase` for constants.
- Keep Dart formatted with the repository's `analysis_options.yaml` formatter settings; run the formatter check before submitting.
- Keep tests under `test/` with descriptive `*_test.dart` names. Prefer tests around domain behavior and state outcomes.
- Preserve Firebase as optional and keep local fallback behavior intact. Do not introduce analytics, production credentials, or external-service writes without explicit approval.
- Avoid committing generated output, local environment files, browser profiles, or authentication artifacts.

## Git hooks

Install the checked-in pre-commit hook for this clone with:

```sh
git config core.hooksPath .githooks
```

The hook runs the Dart formatter check, analyzer, and Flutter test suite. This is a local Git setting and is not enabled by cloning alone.
