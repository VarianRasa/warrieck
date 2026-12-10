---
name: "Warrieck Neo-Brutal"
description: "Neo-brutalist dark athletic design system combining sharp 0px geometry, bold 2px borders, and Warrieck's electric cyan and cobalt-violet logo palette."
colors:
  primary: "#00C8FF"
  on-primary: "#002B38"
  primary-container: "#003546"
  on-primary-container: "#BEE9FF"
  secondary: "#A594FF"
  on-secondary: "#1D0061"
  secondary-container: "#330098"
  on-secondary-container: "#E6DEFF"
  tertiary: "#BAC6E6"
  on-tertiary: "#243049"
  error: "#FFB4AB"
  on-error: "#690005"
  error-container: "#93000A"
  on-error-container: "#FFDAD6"
  background: "#10131C"
  on-background: "#E0E2EF"
  surface: "#10131C"
  surface-container-lowest: "#0B0E17"
  surface-container-low: "#161924"
  surface-container: "#1B1F2B"
  surface-container-high: "#252938"
  surface-container-highest: "#303546"
  on-surface: "#E0E2EF"
  on-surface-variant: "#A9AAB7"
  outline: "#86939A"
  outline-variant: "#4E566E"
  light-ground: "#E9ECF4"
  light-outline-variant: "#A8B0C6"
  light-secondary: "#5B3DF0"
typography:
  mono-clock:
    fontFamily: "Source Code Pro"
    fontSize: 96px
    fontWeight: 700
    lineHeight: 100px
    letterSpacing: -2px
  mono-clock-mobile:
    fontFamily: "Source Code Pro"
    fontSize: 32px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -1px
  display-lg:
    fontFamily: "Mona Sans"
    fontSize: 40px
    fontWeight: 700
    lineHeight: 46px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Mona Sans"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Mona Sans"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Mona Sans"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: 0px
  title-md:
    fontFamily: "Mona Sans"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Commissioner"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Commissioner"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Mona Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.25px
  label-sm:
    fontFamily: "Mona Sans"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.25px
  mono-label:
    fontFamily: "Source Code Pro"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.5px
rounded:
  sm: 0px
  DEFAULT: 0px
  md: 2px
  lg: 4px
  full: 9999px
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 16px
  gutter-lg: 24px
  gutter-xl: 32px
  section: 40px
  page-margin: 32px
motion:
  state-change:
    duration: 100ms
    timingFunction: ease-out
  surface-enter:
    duration: 200ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
---

## Overview

**Warrieck Neo-Brutal** is a raw, high-contrast neo-brutalist design system built for gym and home-training web applications. Anchored in the Warrieck emblem's midnight obsidian surfaces (`#0B0E17`), crisp silver-white typography (`#E0E2EF`), electric cyan (`#00C8FF`), and cobalt-violet (`#A594FF`) accents, it replaces soft elevation with sharp `0px` corners, bold `2px` structural borders, and unmistakable tabular-numeral countdown typography.

- **Brand Personality:** Raw, kinetic, disciplined, and unapologetically functional.
- **Target Audience:** Athletes, CrossFit/HIIT practitioners, and coaches running AMRAP, For Time, Tabata, EMOM, and custom interval sessions on desktop screens.
- **Design Style:** Neo-Brutalism — flat, high-contrast color blocking, heavy `2px` crisp borders, zero-radius sharp corners, and prominent monospace labels.
- **App entry:** dark is the default (`ThemeModeNotifier.defaultIsDark`); Settings still offers System / Light / Dark. Light mode is a same-palette counterpart (powder ground `#E9ECF4`, white wells, slate-blue borders, deep violet `#5B3DF0` secondary) — never the retired paper world.
- **Shell:** screens own `NeoScaffold`. At ≥1024px a 240px left rail spans the full viewport height beside the workspace header band; 720–1024px uses a 76px icon rail; below 720px a bottom `NavigationBar`. Rail destinations: Dashboard `/`, Interval Timer `/tabata-setup`, Workout History `/history`, Settings `/settings`, with the training streak in the rail footer.

## Colors

The palette uses deep midnight obsidian neutrals (`#10131C` surface, `#0B0E17` recessed clock wells matching the Warrieck emblem) paired with high-visibility `2px` slate borders (`#4E566E`), **Electric Cyan** (`#00C8FF`) for primary actions, and **Cobalt Violet** (`#A594FF`) for secondary work/rest phase indicators.

- **Primary (`#00C8FF`):** Reserved for primary start/resume actions, active navigation blocks, and peak effort states. Paired with deep ocean-ink `#002B38` (`on-primary`) for maximum contrast. The electric cyan is the same accent in both schemes.
- **Secondary (`#A594FF`):** Used for secondary timer modes (For Time, EMOM) and progress indicators. In light mode the secondary deepens to `#5B3DF0` for AA contrast.
- **Surfaces:** Step outward from recessed `#0B0E17` (`surface-container-lowest`) for live timer wells, to `#10131C` (`surface`), `#161924` (`surface-container-low`), `#1B1F2B` (`surface-container`), and `#252938` (`surface-container-high`), separated by bold `2px` `#4E566E` (`outline-variant`) borders.
- **WorkoutColors (per-format accents, both schemes):** AMRAP / TABATA / work = cyan family; FOR TIME / EMOM / rest = violet family. Dark: cyan `#00C8FF`, violet `#A594FF`. Light: deep cyan `#00719E`, deep violet `#5B3DF0`.

## Typography

A three-role font system balances athletic presence with technical precision:

- **Mona Sans** (`headline`): Wide, confident grotesque letterforms for workout titles, mode names, and section headers.
- **Commissioner** (`body`): Clean humanist sans-serif for descriptions, form labels, and settings copy.
- **Source Code Pro** (`mono`): Strictly `tabular-nums` for countdown clocks, round counters, and duration metrics so digits never jitter as seconds tick down.

Fonts load via the `google_fonts` package (Mona Sans, Commissioner, Source Code Pro). All numerals and mono labels use Source Code Pro with tabular figures; workout-mode tags and phase labels are uppercase `label-sm` mono.

## Layout & Spacing

Desktop layouts use a **Persistent Left Rail + Split Workspace** architecture: a fixed left navigation rail (`Dashboard`, `Interval Timer`, `Workout History`, `Settings`) paired with a fluid main workspace (max width 1200px, 24px–32px gutters). Every spacing token sits on a strict `8px` grid with a `4px` micro-step. Breakpoints: rail ≥1024px (240px full), 720–1024px (76px icon rail), <720px (bottom navigation bar). Page padding steps 16 / 24 / 32px by width.

## Elevation & Depth

**Warrieck Neo-Brutal** uses **Bold Borders + Flat Color Blocking** rather than soft shadows or glassmorphism. Every card, input, button, and layout region is framed by crisp `2px` `outline-variant` (`#4E566E`) or `primary` (`#00C8FF`) structural borders, creating unmistakable neo-brutalist separation. Elevation tokens are 0 (flat surfaces) with 8 reserved for menus/dialogs; `hairlineWidth` (1px) is reserved for dividers and the header-band rule.

## Shapes

**Neo-Brutal Sharp** — zero-radius architectural corners (`0px` default for cards, inputs, and timer wells; `2px` for buttons/medium containers; `4px` for dialogs/hero frames; `9999px` reserved strictly for circular switch thumbs). Pill-shaped buttons and chips are intentionally retired.

## Motion & Micro-interaction

Motion is crisp and mechanical. Button presses and tab switches respond in `100ms` so starting or pausing a timer mid-workout feels instantaneous. Timer phase transitions (`Work` to `Rest`) cross-fade in `200ms`. Nothing loops or pulses decoratively.

## Voice & Content Strategy

- **Tone:** Direct, athletic, and practical — zero fluff or buzzwords.
- **Capitalisation:** Sentence case for descriptions and settings; uppercase `label-sm` mono tags for workout modes (`AMRAP`, `FOR TIME`, `TABATA`, `EMOM`) and phase indicators (`WORK INTERVAL`, `READY TO TRAIN`).
- **Button Labels:** Action-oriented verb phrases (`Start Session`, `Pause Timer`, `Save Routine`, `Add Exercise`).
- **Numbers & Units:** Always use `tabular-nums` and zero-padded `MM:SS` format (`01:00`, `00:20`).

## Components

Flutter implementations live in `lib/widgets/` and `lib/theme/`:

- **Button** → `NeoPrimaryButton` (cyan filled, 2px radius), `TimerControls` (Start/Pause/Finish/Reset), `TimerSetupActions` (Reset + Start bar) — filled primary `#00C8FF` with `onPrimary` ink text.
- **Card/Panel** → `NeoPanel` / `paperPanelDecoration` (surface-container fill, 2px outline-variant border, 0px radius); `AnimatedCard` swaps the border to primary on hover.
- **Chip/Tag** → `NeoTag` mono uppercase labels, `ChoiceChip` filters, mode segment tabs (active = primary fill).
- **Input Field** → filled `surface-container-lowest`, 2px structural border, cyan focus ring, square corners.
- **Shell** → `NeoScaffold` (rail + header band), `AppHeaderBand`, `HeaderBackButton`, `AppPageShell`/`TimerPageShell` (pure layout wrappers: padding + max-width centering).
- **Timer display** → `TimerDisplay` recessed well with `TickStrip`, Source Code Pro numerals (96px prominent / 64px), live-region semantics (`label, time, supportingText`).

## Do / Don't

- Do keep the 2px structural border on every raised surface; do use the recessed `surface-container-lowest` well for live readouts.
- Don't reintroduce radius >4px, pill buttons, soft shadows, or cream/paper grounds.
- Don't add new accent hues — cyan and violet carry every format and state. Semantic error red is the only third accent.
