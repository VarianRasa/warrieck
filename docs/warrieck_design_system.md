---
name: "Warrieck Neo-Brutal"
description: "Neo-brutalist dark athletic design system combining sharp 0px geometry, bold 2px borders, and Warrieck's electric cyan and cobalt-violet logo palette."
---

## Overview

**Warrieck Neo-Brutal** is a raw, high-contrast neo-brutalist design system built for gym and home-training web applications. Anchored in the Warrieck emblem's midnight obsidian surfaces (`#0B0E17`), crisp silver-white typography (`#E0E2EF`), electric cyan (`#00C8FF`), and cobalt-violet (`#A594FF`) accents, it replaces soft elevation with sharp `0px` corners, bold `2px` structural borders, and unmistakable tabular-numeral countdown typography.

- **Brand Personality:** Raw, kinetic, disciplined, and unapologetically functional.
- **Target Audience:** Athletes, CrossFit/HIIT practitioners, and coaches running AMRAP, For Time, Tabata, EMOM, and custom interval sessions on desktop screens.
- **Design Style:** Neo-Brutalism — flat, high-contrast color blocking, heavy `2px` crisp borders, zero-radius sharp corners, and prominent monospace labels.

## Colors

The palette uses deep midnight obsidian neutrals (`#10131C` surface, `#0B0E17` recessed clock wells matching the Warrieck emblem) paired with high-visibility `2px` slate borders (`#4E566E`), **Electric Cyan** (`#00C8FF`) for primary actions, and **Cobalt Violet** (`#A594FF`) for secondary work/rest phase indicators.

- **Primary (`#00C8FF`):** Reserved for primary start/resume actions, active navigation blocks, and peak effort states. Paired with deep ocean-ink `#002B38` (`on-primary`) for maximum contrast.
- **Secondary (`#A594FF`):** Used for secondary timer modes (For Time, EMOM) and progress indicators.
- **Surfaces:** Step outward from recessed `#0B0E17` (`surface-container-lowest`) for live timer wells, to `#10131C` (`surface`), `#161924` (`surface-container-low`), `#1B1F2B` (`surface-container`), and `#252938` (`surface-container-high`), separated by bold `2px` `#4E566E` (`outline-variant`) borders.

```yaml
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
```

## Typography

A three-role font system balances athletic presence with technical precision:
- **Mona Sans** (`headline`): Wide, confident grotesque letterforms for workout titles, mode names, and section headers.
- **Commissioner** (`body`): Clean humanist sans-serif for descriptions, form labels, and settings copy.
- **Source Code Pro** (`mono`): Strictly `tabular-nums` for countdown clocks, round counters, and duration metrics so digits never jitter as seconds tick down.

```yaml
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
```

## Layout & Spacing

Desktop layouts use a **Persistent Left Rail + Split Workspace** architecture: a fixed `220px` left navigation rail (`Dashboard`, `Interval Timer`, `History`, `Settings`) paired with a fluid `12-column` main workspace (`max-w-6xl`, `24px`–`32px` gutters). Every spacing token sits on a strict `8px` grid with a `4px` micro-step.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 16px
  gutter-lg: 24px
  gutter-xl: 32px
  section: 40px
  page-margin: 32px
```

## Elevation & Depth

**Warrieck Neo-Brutal** uses **Bold Borders + Flat Color Blocking** rather than soft shadows or glassmorphism. Every card, input, button, and layout region is framed by crisp `2px` `outline-variant` (`#4E566E`) or `primary` (`#00C8FF`) structural borders, creating unmistakable neo-brutalist separation.

## Shapes

**Neo-Brutal Sharp** — zero-radius architectural corners (`0px` default for cards, buttons, inputs, and timer wells; `2px` for medium containers; `4px` for hero frames; `9999px` reserved strictly for circular switch thumbs).

```yaml
rounded:
  sm: 0px
  DEFAULT: 0px
  md: 2px
  lg: 4px
  full: 9999px
```

## Motion & Micro-interaction

Motion is crisp and mechanical. Button presses and tab switches respond in `100ms` so starting or pausing a timer mid-workout feels instantaneous. Timer phase transitions (`Work` to `Rest`) cross-fade in `200ms`. Nothing loops or pulses decoratively.

```yaml
motion:
  state-change:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 200ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone:** Direct, athletic, and practical — zero fluff or buzzwords.
- **Capitalisation:** Sentence case for descriptions and settings; uppercase `label-sm` mono tags for workout modes (`AMRAP`, `FOR TIME`, `TABATA`, `EMOM`) and phase indicators (`WORK INTERVAL`, `READY TO TRAIN`).
- **Button Labels:** Action-oriented verb phrases (`Start Session`, `Pause Timer`, `Save Routine`, `Add Exercise`).
- **Numbers & Units:** Always use `tabular-nums` and zero-padded `MM:SS` format (`01:00`, `00:20`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
