---
version: 1
slug: "lib-screens-standalone-timer-screen-dart"
primary_target: "lib/screens/standalone_timer_screen.dart"
related_targets: ["lib/screens/settings_screen.dart","lib/screens/workout_history_screen.dart","lib/screens/my_exercises_screen.dart","lib/screens/workout_timer_screen.dart"]
---

# Surface brief — Warrieck wholesale redesign (timer, settings, history, routines)

Scope: every route of the Flutter app; primary target `lib/screens/standalone_timer_screen.dart` (matches the reference comp directly). Mode: Operate.
Audience/task: athlete mid-workout configuring or running an interval timer; also browsing routines/history and changing settings between sessions.
Constraints: preserve all behavior, providers, routes, copy semantics and tests; Firebase stays optional; tabular numerals; AA body contrast; works at phone and desktop widths.

## Direction contract

THESIS: The timer is a printed instrument panel, not an app screen of floating cards — one hairline-framed sheet per page with the running numbers printed huge, refusing the previous blue Material rainbow-card look.
OWN-WORLD: Warm grey paper ground (#E7E7E1 light, #111110 dark); inset panel (#F5F5F1 / #1D1D1A) with a 1px ink border and 12px radius; every inner division a 1px hairline; ink #1B1B19 type; a single soft mint band (#DCE9DC) carries the WORK phase and tick strip; black ink is the only primary button color; flat, zero elevation except dialogs.
STORY: User lands on My Workout Routines (same framed sheet), picks a format, configures intervals in label/value hairline rows on the right or above, presses the black bar, and reads the huge countdown across the room; settings and history are later sheets of the same paper.
FIRST VIEWPORT: Framed panel inset on the grey ground; header row (wordmark + sound/history/settings actions) divided by a hairline; left cell = tick strip over mint band with oversized `00:30` and cycle count `1/32`; right column = label-left/value-right setting rows, then a full-width black SAVE/START bar, then REMAINING readout; phone widths stack the same cells vertically, nothing reorders.
FORM: Direction pinned whole by the owner-supplied reference photo ("lihat contoh desain ui workout timer berikut ... diganti semuanya sesuai dengan desain pada foto tersebut"). seed: none (pinned) — quoted pin: "bisakah di migrasi besar besaran ... agar dirombak desainnya agar seperti contoh desain ui foto tersebut ... begitupun untuk settings dan history bahkan pages di my workout routinenya juga disesuaikan".
FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
