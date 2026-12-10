# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

[Assumed from repo evidence — subagent brief carried no interview; revisit with owner.] People training with interval timers (AMRAP, FOR TIME, TABATA, EMOM) on phone or browser, often mid-workout with the timer running, plus users building and re-running their own workout routines at home or in a gym.

## Product Purpose

Warrieck is a local-first Flutter workout timer: build interval sessions and custom routines, run them with cues, and review history. Success is a timer the user can set up in seconds and read across the room while training. Firebase sync is optional and must never block local use.

## Positioning

A raw, kinetic timer instrument: interval formats and custom routines with local-first storage, instead of a gamified fitness feed.

## Operating Context

Flutter app shipping to web and native targets. Riverpod state, GoRouter routes (`/` routines home, `/history`, `/settings`, `/*-setup` standalone timers, `/workout-timer`, `/workout-detail/:id`, `/add-workout`). SharedPreferences is the fallback store; Firebase Auth/Firestore sync when configured.

## Capabilities and Constraints

- Standalone AMRAP / FOR TIME (incl. no-time-cap) / TABATA / EMOM timers with saved timers, sound and vibration cues, wakelock during sessions.
- Custom workout routines with exercises, favorites/recent retention, search and filters; workout history with statistics.
- Settings: theme mode, sound, vibration, keep-screen-on, reminders, backup/restore, sync status.
- Firebase stays optional; local fallback must remain intact. No analytics or external-service writes without explicit approval.

## Brand Commitments

- Name and logo: Warrieck (`assets/images/warrieckTimerLogo.png`).
- 2026-12-10 redesign (owner decision): the whole app migrated to the owner's Figma frames (`Untitled`, file `9c1tQDAAmoPqJiXg5fqLcv`) and `docs/warrieck_design_system.md` — Neo-Brutal dark-first world: midnight obsidian `#10131C`, bold 2px slate borders `#4E566E`, 0px radius, electric cyan `#00C8FF` + cobalt violet `#A594FF`, Mona Sans / Commissioner / Source Code Pro via `google_fonts`, 240px left rail on desktop (76px icon rail on tablets, bottom nav on phones). This supersedes the earlier paper-and-ink/mint world, which is retired; light mode is now a same-palette counterpart, not paper.

## Evidence on Hand

- Owner's Figma file (2026-12-10): Dashboard, Interval Timer Studio, Add Workout Routine, Settings, Workout History frames; `docs/warrieck_design_system.md` is the token source.
- Repo: `README.md`, `AGENTS.md`, `FIREBASE_SETUP.md`, `WEB_DEPLOYMENT.md`.

## Product Principles

- Readable at arm's length while training; numbers first, chrome second.
- Local-first: a timer session never depends on network or sign-in.
- One visual system across every route; settings/history/routines are the same panel language as the timer, not separate theming.

## Accessibility & Inclusion

[Assumed] Large timer numerals, live-region semantics on the running timer, system text scaling respected. No product-specific WCAG target was confirmed in the brief; keep body text at AA contrast against its surface.
