# Firebase setup

Firebase integration is enabled for Android, Web, and iOS and remains optional at runtime.

## Current scope

- Firebase initializes in `lib/services/backend_service.dart`.
- The app signs in anonymously when Firebase is configured and syncs workouts, saved timers, workout history, and supported settings under `users/{uid}`.
- Manual sync reconciles the supported records and settings bidirectionally, applies pending deletes, and retains conflict metadata.
- SharedPreferences remains the local fallback when initialization, authentication, or Firestore requests fail.
- Android uses `android/app/google-services.json` for Firebase project `warrieck-timer` and package `com.example.warrieck`.
- iOS uses FlutterFire-generated options for registered bundle ID `com.example.warrieck`. `firebase_core` receives these options in Dart during initialization, so `GoogleService-Info.plist` is not required by the current setup.

## Firebase Console prerequisites

1. Enable **Anonymous** in Firebase Authentication > Sign-in method.
2. Create the Firestore database.
3. Firestore rules are deployed to `warrieck-timer` with `firebase deploy --only firestore:rules --project warrieck-timer`.
4. Confirm the Android package name remains `com.example.warrieck`, or download a new `google-services.json` after changing it.

The CLI account has access to the project; Firestore rules deployment completed successfully.

## Platform status

- Android: configured and verified with `flutter build apk --debug`.
- Web: Firebase Web app `1:100645250968:web:a2c30d2b3dc8d9f70d2ded` is configured through the official FlutterFire CLI output in `lib/firebase_options.dart`. Firebase Web initializes with those options and falls back to local storage if initialization or anonymous authentication fails.
- iOS (deferred): Firebase app `1:100645250968:ios:4d472da5fef5631a0d2ded` is registered for `com.example.warrieck`; FlutterFire generated official iOS options in `lib/firebase_options.dart`, and backend initialization uses those options on iOS. Native iOS build, anonymous Auth, Firestore, and notification runtime are intentionally out of current scope and remain unverified.
- Settings synchronization and deterministic conflict reconciliation are implemented. Enable Anonymous Authentication in the Firebase Console before expecting sync; without it, local storage remains available.

## Acceptance checks

- Built web artifact served locally at `http://127.0.0.1:8080` loaded with page title `Warrieck`, Flutter host, and canvas present.
- The web app reached the main route `/#/` without JavaScript errors after web platform guards were added for Firebase, notifications, and wakelock.
- Browser console reported only the expected web fallback message: `Notification permissions are not available on web.`
- The web entrypoint, `main.dart.js`, manifest, fonts, and CanvasKit asset loaded successfully over HTTP.
- Live Hosting Web browser session verified Firebase Web initialization and anonymous sign-in (`Firebase backend ready`) with zero JavaScript console errors on the root route. Manual Settings sync and cross-session Firestore workout readback were verified. iOS uses generated Dart options and has not yet been built or run on a native host.

## Verification

```text
flutter analyze       pass
flutter test          pass
flutter build apk --debug --no-pub  pass
flutter build web --no-pub --release  pass
firebase deploy --only firestore:rules --project warrieck-timer  pass
firebase deploy --only hosting --project warrieck-timer  pass
Live browser: anonymous Firebase Auth initialized; zero console errors on root route
Live Settings > Coba lagi: UI reported `Tersinkron`, updated its last-sync timestamp, and browser network recorded successful Firestore Listen/Write channel requests (HTTP 200); no console errors
Live Firestore verification: created a uniquely named disposable workout and confirmed its exact document through authenticated Firestore REST (HTTP 200). In a separate cross-session test, two independent browser contexts initially had different anonymous UIDs; a test-only Firebase Web Auth IndexedDB transfer gave the second context the first UID. After clearing second-context app storage, manual sync read the workout into its local store and authenticated REST confirmed the same Firestore document. The exact disposable document was removed with Firebase CLI credentials and verified as HTTP 404. This validates Web cross-session synchronization only; it does not validate native iOS behavior or make Auth state transfer a production feature. Independent anonymous identities remain separate users.
Live routes `/`, `/history`, `/settings`, `/amrap-setup`, `/for-time-setup`, `/tabata-setup`, `/emom-setup`  HTTP 200
```
