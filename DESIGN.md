---
name: Warrieck
description: Paper-and-ink workout timer — hairline-framed sheets, oversized tabular numerals, one mint accent.
colors:
  ink: "#1B1B18"
  paper: "#F5F5F0"
  paper-raised: "#FBFBF7"
  ground: "#E7E7E0"
  hairline: "#C6C6BA"
  outline-strong: "#9A9A90"
  secondary-text: "#5C5C54"
  mint-band: "#DCE9DC"
  mint-deep: "#3E7A4E"
  ink-dark: "#ECECE3"
  paper-dark: "#1D1D1A"
  ground-dark: "#111110"
  hairline-dark: "#45443A"
  mint-band-dark: "#2C4634"
  error: "#B3261E"
typography:
  display:
    fontFamily: "NotoSans, Roboto, sans-serif"
    fontSize: "88px"
    fontWeight: 600
    letterSpacing: "-2.5px"
    fontFeature: "tabularFigures"
  headline:
    fontFamily: "NotoSans, Roboto, sans-serif"
    fontSize: "28px"
    fontWeight: 600
    letterSpacing: "-0.4px"
  title:
    fontFamily: "NotoSans, Roboto, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    letterSpacing: "-0.2px"
  body:
    fontFamily: "NotoSans, Roboto, sans-serif"
    fontSize: "14px"
    fontWeight: 400
  label:
    fontFamily: "NotoSans, Roboto, sans-serif"
    fontSize: "12px"
    fontWeight: 700
    letterSpacing: "1.2px"
rounded:
  sm: "4px"
  md: "8px"
  lg: "10px"
  panel: "12px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "16px"
  lg: "24px"
  panel-inset: "10px"
components:
  button-primary:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.paper}"
    rounded: "{rounded.pill}"
    padding: "12px 20px"
  button-primary-bar:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.paper}"
    rounded: "{rounded.sm}"
    padding: "12px 20px"
  button-outlined:
    textColor: "{colors.ink}"
    rounded: "{rounded.pill}"
    padding: "12px 20px"
  card:
    backgroundColor: "{colors.paper-raised}"
    textColor: "{colors.ink}"
    rounded: "{rounded.md}"
    padding: "16px"
  chip-selected:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.paper}"
    rounded: "{rounded.pill}"
    padding: "6px 10px"
---

## Overview

Warrieck's visual world is a printed instrument sheet, translated from the owner-supplied "timetra" reference (2026-12-10): every route is one flat panel with a 1px ink frame inset 10px from a grey page ground, inner divisions are 1px hairlines, and the running countdown is printed oversized in tabular numerals over a pale mint band with a tick ruler. Mode is Operate: navigation and controls stay familiar platform widgets; the world contributes type, palette, density, and the tick-band signature. Dark is the same sheet in charcoal paper (the app's historical default theme), not a separate design.

## Colors

Light: ink `#1B1B18` on paper `#F5F5F0`, raised sheets `#FBFBF7`, ground `#E7E7E0`, hairline `#C6C6BA`, strong outline `#9A9A90`, secondary text `#5C5C54`, mint band `#DCE9DC` with deep mint `#3E7A4E`. Dark: ink-inverse `#ECECE3` on `#1D1D1A`, ground `#111110`, hairline `#45443A`, mint band `#2C4634`. Error stays `#B3261E`/`#FFB4AB`.
Per-format hues (`WorkoutColors`) are muted identity markers for ticks/icons/chips only — never large fills: AMRAP `#9A5B28`, FOR TIME `#4E7A86`, TABATA `#4E8F5F`, EMOM `#676FA8`; WORK `#2E7D46`, REST `#A15A3C` (dark variants are lifted equivalents). User-chosen workout colors remain user data and render as-is on their own tiles/chips.

## Typography

NotoSans (bundled regular; platform fallback syntheses weights). Display numerals: 88px, weight 600, letter-spacing −2.5px, `tabularFigures`, scaled down with `FittedBox` rather than shrinking layout. Headlines 600 with slight negative tracking; labels are 700 uppercase-feeling small caps via letter-spacing 1.2px. Body from the Material 2021 scale at 14px.

## Layout

Ground fills the viewport; the sheet is inset by a 10px panel margin and framed by a 1px ink border (radius 12, clipped). Page padding steps 16/24/32 at the 600/1200 breakpoints (`AppTheme.pagePadding*`); content max-widths stay 1200 (pages), 960 (timer), 800 (forms). Timer setup on wide screens is the reference topology: readout cell left, setting rows right, one vertical hairline between; below 760px the same cells stack in reading order. Run view adds a REMAINING / CYCLES stats row under the band, divided by a top hairline.

## Elevation & Depth

Flat by design: cards, buttons, chips, and sheets have elevation 0 and read through hairline borders and tonal steps (`surfaceContainerLowest/Low/…`), never shadows. Only dialogs and menus lift (elevation 8) with a hairline border. No gradients, no glass, no offset shadows.

## Shapes

Near-square instrument geometry: panel 12px, large 10px, medium 8px, small 4px (`AppTheme.radius*`). Pills (999px) are reserved for actions and chips; the setup START action is the rectangular black bar from the comp (radius 4, full-width of its column); the running primary action is a large ink circle/pill. Icon tiles are hairline squares.

## Components

- **Sheet** (`AppPageShell` framed / `TimerPageShell`): ground + ink-framed panel. Nested timer content uses `framed: false` inside `TimerPageShell`'s single frame.
- **TimerDisplay**: mint-tinted band (accent at 15% over raised paper) with `TickStrip` ruler (progress tick in accent, `R` rest markers), oversized tabular time, then a label row: small accent icon + phase label, hairline, supporting text. Live-region semantics preserved.
- **TickStrip** (`paper_panel.dart`): CustomPainter ruler, 7px spacing, taller every 5th tick; neutral in setup preview, accent-marked while running.
- **HairlineRow / setting panels**: label-left/value-right rows with bottom hairlines; editable settings are flat hairline panels (`surfaceContainerLowest`, 8px radius) holding standard dropdowns/checkbox rows.
- **Buttons**: primary = ink fill/paper text pill, elevation 0; outlined = hairline-to-strong-outline pill with ink text; `TimerSetupActions` = outlined Reset + expanded black Start bar. Switches/chips/segmented buttons use ink as the selected color.
- **Cards & lists**: raised paper, 1px `outlineVariant` frame, 8px radius; hover darkens the frame to ink (no scale/translation).
- **Dialogs**: raised paper, 10px radius, strong-outline 1px frame, centered title; destructive confirm keeps the error-container fill.

## Do's and Don'ts

- Do: put numbers first (tabular, oversized), divide with hairlines, keep one mint accent per phase, keep every action a standard labeled Material control.
- Do: reuse `AppPageShell`/`TimerPageShell`, `TimerDisplay`, `TickStrip`, and theme tokens instead of new per-screen colors or radii.
- Don't: reintroduce seed-blue Material primaries, per-format rainbow fills, card elevation/shadows, gradients, or rounded-rect cards floating on the page without the sheet frame.
- Don't: duplicate the hero time as a second plain `Text` outside the REMAINING cell (tests assert the readout via `TimerDisplay.time` plus the intentional remaining-cell duplicate).
- Don't: let Firebase or network state change the sheet layout; local-first rendering must be identical offline.
