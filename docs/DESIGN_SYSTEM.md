---
name: "PinTalk Design System"
description: "Warm cream, forest teal, and burnt terracotta field-ready design system for PinTalk's voice-first live location, Operations, and Ride interfaces."
---

## Overview

PinTalk is a voice-first, live-location coordination app built for outdoor reliability: 1:1 and small-group circles, field Operations teams, and Cycling/Motorbike/Trek rides. The visual language balances **warm, sunlit legibility** with **high-contrast tactical clarity**—combining a paper-warm cream canvas, deep forest teal for spatial/location trust, and burnt terracotta for active voice and urgent action.

- **Style:** Tactile Modern Utility — grounded, high-contrast, glare-resistant surfaces with pill-shaped controls, clean tonal containers, and a persistent dark call bar.
- **Target Audience:** Friends coordinating meetups, field volunteers/leads managing crowd zones, and riders staying connected hands-free on the move.
- **Theme Polarity:** Light mode primary for outdoor daylight readability, paired with a deep charcoal-slate Mini Call Bar for unmistakable active-call status.

## Colors

The palette pairs a **Forest Teal** primary for location, DIGIPIN, Safe Zones, and lens identity with a **Burnt Terracotta** secondary for live voice, PTT, and primary actions. Status and quick-call chips use warm amber and crimson tints paired with dark ink so every badge remains legible in bright outdoor light.

- **Primary (Forest Teal):** Spatial trust, live pins, DIGIPIN chips, Safe Zones, and Operations/Ride lens indicators.
- **Secondary (Burnt Terracotta):** Active microphone, Push-to-Talk, primary FAB, and active navigation tab.
- **Warm Cream & Stone Neutrals:** Reduces harsh white glare on mobile screens while separating metric tiles and bottom sheets cleanly via tonal steps.

```yaml
colors:
  teal-tint: "#DCECE8"
  on-teal-tint: "#0A4D41"
  terracotta-halo: "#F3D5CB"
  on-terracotta-halo: "#6E1A00"
  amber-tint: "#F4ECD6"
  on-amber-tint: "#573E00"
  sos-tint: "#F9E3DB"
  on-sos-tint: "#8C1810"
  avatar-indigo: "#2E4374"
  on-avatar-indigo: "#FFFFFF"
  call-bar: "#19201D"
  on-call-bar: "#FFFFFF"
  call-bar-muted: "#A9B3AE"
  light:
    primary: "#0E6B5B"
    on-primary: "#FFFFFF"
    primary-container: "#005144"
    on-primary-container: "#B7FFEC"
    secondary: "#B32B00"
    on-secondary: "#FFFFFF"
    secondary-container: "#FD5F35"
    on-secondary-container: "#3C0800"
    tertiary: "#723525"
    on-tertiary: "#FFFFFF"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#93000A"
    background: "#FBF9F3"
    on-background: "#1B1C19"
    surface: "#FBF9F3"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F5F3EE"
    surface-container: "#F0EEE8"
    surface-container-high: "#EAE8E2"
    surface-container-highest: "#E4E2DD"
    on-surface: "#1B1C19"
    surface-variant: "#DAE5E0"
    on-surface-variant: "#3F4946"
    outline: "#6F7975"
    outline-variant: "#BEC9C4"
  dark:
    primary: "#86D5C1"
    on-primary: "#00382E"
    primary-container: "#0E6B5B"
    on-primary-container: "#B7FFEC"
    secondary: "#FFB4A1"
    on-secondary: "#611300"
    secondary-container: "#B32B00"
    on-secondary-container: "#FFDBD2"
    tertiary: "#FFB5A1"
    on-tertiary: "#551F11"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    background: "#131410"
    on-background: "#E4E2DD"
    surface: "#131410"
    surface-container-lowest: "#0E0F0B"
    surface-container-low: "#1B1C19"
    surface-container: "#1F201C"
    surface-container-high: "#2A2A27"
    surface-container-highest: "#353531"
    on-surface: "#E4E2DD"
    surface-variant: "#3F4946"
    on-surface-variant: "#BEC9C4"
    outline: "#88938F"
    outline-variant: "#3F4946"
```

## Typography

PinTalk pairs **Alata** for crisp, geometric headings and screen titles with **Instrument Sans** for highly legible body text, chips, and status labels. **Source Code Pro** is reserved for offline DIGIPIN codes (`422-6J5-CK59`), GPS accuracy readouts, and live ride/telemetry figures using `tabular-nums`.

```yaml
typography:
  display-lg:
    fontFamily: "Alata"
    fontSize: 36px
    fontWeight: 400
    lineHeight: 44px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Alata"
    fontSize: 28px
    fontWeight: 400
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Alata"
    fontSize: 26px
    fontWeight: 400
    lineHeight: 32px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Alata"
    fontSize: 20px
    fontWeight: 400
    lineHeight: 26px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Instrument Sans"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  body-md:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 14px
    letterSpacing: 0.3px
  mono-md:
    fontFamily: "Source Code Pro"
    fontSize: 13px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.4px
```

## Layout & Spacing

Mobile-first **390px fluid grid** with `16px` horizontal page margins, `12px` card/row spacing, and generous `48px+` touch targets for one-handed outdoor and in-motion use. Map-first screens (`TalkScreen`) float controls over the full-bleed map with a `24px`-radius bottom sheet anchored to the lower half.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 16px
```

## Elevation & Depth

Hierarchy relies on **tonal surface steps** (`surface` → `surface-container-low` → `surface-container`) and crisp `1px` `outline-variant` hairlines rather than heavy drop shadows. Floating map controls, the Talk bottom sheet, and the dark Mini Call Bar use subtle ambient elevation (`shadow-md` / `shadow-lg`) to separate from live map tiles.

## Shapes

Pill-first interactive controls (`9999px`) for lens switchers, segmented tabs, quick-call chips, and DIGIPIN badges; `14px`–`16px` rounded rectangles for metric tiles, banners, and avatar tiles; `24px` top corners for bottom sheets.

```yaml
rounded:
  sm: 6px
  DEFAULT: 12px
  md: 14px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Motion is crisp and functional. Tap-to-talk, chip toggles, and segmented tab switches respond within `100ms` so voice actions feel immediate. Bottom sheets enter smoothly with deceleration, and active-mic halos pulse subtly only while audio is live.

```yaml
motion:
  state-change:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone of voice:** Direct, calm, and field-tested. Short, scannable phrases ("Not here yet. Tap the phone button to ring Hemanth.", "Long-press the map to set a meet point", "Hands-free: mic is open"). Avoid marketing fluff or technical jargon.
- **Capitalisation:** Sentence case for all status messages, banners, and sheet descriptions; concise title/label case for quick-call chips (`On site`, `Crowd building`, `Slow down`, `Regroup`) and persona lens names (`Core`, `Operations`, `Ride`).
- **Terminology:** Use **Circles** (groups up to 8), **Lens** (`Core`, `Operations`, `Ride`), **DIGIPIN** (`XXX-XXX-XXXX`), **Safe Zones**, **Meet Point**, and **HOLD SOS**.
- **Numbers & units:** Always use `tabular-nums` for distances (`233.6 km`, `18.4 km`), speeds (`34 km/h`), timers (`00:42:18`), GPS accuracy (`+/- 5 m`), and DIGIPIN codes.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **List** → `@components/list.html` — `list-single`, `list-two-line`, `list-leading-icon`, `list-trailing-action`, `list-interactive`, `list-interactive-2`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`
