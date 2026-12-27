# PinTalk Audit & Next-Release Plan

> Audited against [`gypse007/pintalk`](https://github.com/gypse007/pintalk) at commit `4ed07d4` (`lib/`, `scripts/native/`, `functions/`).

---

## 1. Executive Summary

PinTalk already has strong core primitives (LiveKit voice, real-time GPS pins, offline `DIGIPIN` encoder/decoder, CallKit ringing, Android `MicService`, `IslandOverlay`, Operations & Ride tools). The friction you felt comes from **three structural gaps** rather than missing features:

1. **Lifecycle is tied to the screen, not the session.** `TalkScreen` owns the LiveKit `Room`, GPS stream, `MicService`, and `IslandOverlay`, so pressing Back literally kills the call.
2. **Interaction is buried in a text-heavy bottom sheet.** Over 55–65% of the screen height is consumed by stacked bars, chips, and stat boxes, while map avatars and `DIGIPIN` codes are not tappable.
3. **Ecosystems feel like "mode toggles" instead of purpose-built lenses.** `Operations` and `Ride` show two static cards labeled `FULL` above `Circles` instead of adapting the live experience contextually.

---

## 2. Issue-by-Issue Audit

### A. Call Drops on Back Button (Critical UX Bug)
- **Where:** `lib/talk_screen.dart` (`dispose()`, lines 213–244).
- **Root Cause:** Navigating back pops `TalkScreen`, which unconditionally calls:
  - `_disposeRoom(_room)` (disconnects & disposes LiveKit room)
  - `_posSub?.cancel()` (stops GPS sharing)
  - `islandHide` and `stopMic` (kills the floating island & foreground mic service)
- **Fix Architecture:**
  - Extract a singleton **`ActiveCallSession`** (`ChangeNotifier`) above `MaterialApp` / `Navigator`.
  - `ActiveCallSession` owns: LiveKit `Room`, audio state, per-member mute/volume map, GPS stream, `MeetPoint`, `OpsLogStore`, `RideTracker`, `MicService`, and `IslandOverlay`.
  - Pressing **Back** minimizes `TalkScreen` into a persistent **Mini Call Pill** docked above the bottom nav bar (with speaker dot, room name, Mute/Talk button, and red **Leave** X) — and keeps audio + GPS + Island running seamlessly.
  - Only an explicit **Leave / End** action disconnects the room.

---

### B. Missed Call Alert Only Appears After Reopening App (Bug)
- **Where:** `lib/push.dart` (`_onCallEvent`, lines 135–149), `lib/home_screen.dart` (`_missedLine`, lines 237–256), `functions/index.js` (`sendRing`, lines 139–149).
- **Root Cause:**
  1. `Push._onCallEvent` handles `actionCallAccept` and `actionCallDecline`, **but ignores `Event.actionCallTimeout` and `Event.actionCallEnded`**. When a call rings out while the app is open or warm-backgrounded, nothing emits an in-app missed-call alert.
  2. `functions/index.js` writes `missed.<uid>` at **ring start**, *even before* confirming delivery (`sentOk > 0`), and `HomeScreen` shows no live toast/banner or badge counter on the `Circles` tab — only inline subtitle text that can easily be missed without a visual refresh cue.
  3. On Android, `flutter_callkit_incoming`'s own missed-call notification isn't synced back into PinTalk's in-app state on `resumed`.
- **Fix:**
  - Emit a reactive `Push.missed` broadcast stream on `Event.actionCallTimeout` (and foreground-only `cancel` before accept).
  - Show a persistent **Missed Call Banner / Badge** on `HomeScreen` (with one-tap **Call Back** button) and refresh the `missed` state immediately on `AppLifecycleState.resumed`.
  - In `functions/index.js`, only write `missed.<uid>` when `sentOk > 0` (and skip participants already connected in the room if desired).

---

### C. Ecosystems ("Two Tabs Look Mock") & Visual Hierarchy
- **Where:** `lib/ecosystem.dart` (`EcosystemPicker`, lines 387–536), `lib/home_screen.dart` (lines 720–760), `lib/talk_screen.dart` (bottom sheet lines 2149–2560).
- **Why it feels mock:**
  - The two `FULL` cards (`Operations`, `Ride`) sit permanently above the main `Circles` title like a demo switcher.
  - Selecting either mode doesn't change the core visual story of `HomeScreen` — it just reveals a single small white row beneath the cards.
  - Inside `TalkScreen`, **every** layer stacks vertically at once: error banner → ops toast → ops strip / ride strip → quick calls → accuracy banner → status text → GPS text → meet text → 3 metric tiles → 2 FilterChips → 112 px mic button → hint text.
- **Visual-First Redesign:**
  - **Home Screen:** Make `Circles` clean and live-first:
    - Top bar: Avatar/profile + Search + **Mode Pill** (compact chip: `Core ▾` / `Ops ▾` / `Ride ▾` opening a rich visual mode sheet, not two bulky demo cards).
    - **Live Now** horizontal story strip at top showing active rooms/people with pulsing green rings and distance.
    - Move `Location sharing` from a huge green card to a crisp one-line status pill in the header.
    - Show **missed-call red dot** on the avatar + red pill `Missed · 2m` + one-tap callback icon.
  - **Talk Screen (Map First — 75% Map Visible):**
    - Collapse the bottom panel to a **draggable 3-detent sheet** (`Peek` / `Half` / `Full`):
      - **Peek (default on the move):** Quick PTT/Talk orb + live speaker pill + Navigate + Ring/End.
      - **Half:** Active members horizontal avatar row (tap to focus/mute/navigate), Quick Call chips, Mode strip (Ops/Ride).
      - **Full:** Incident Log / Zone Status Board / Trip Summary / Diagnostics / Privacy.

---

### D. In-Group Navigation (Up to 8 People) + In-App Navigation + Clickable `DIGIPIN`
- **Where:** `lib/talk_screen.dart` (`_navigate`, lines 1245–1273; `markers`, lines 1998–2030), `scripts/native/MainActivity.kt` (lines 150–163), `lib/digipin.dart`.
- **Current Gaps:**
  - `MainActivity.kt` launches `https://www.google.com/maps/dir/?api=1&destination=$lat,$lng` (no origin, no multi-stop waypoints).
  - Map avatars (`Marker` children) have **zero tap handlers** — tapping a friend's avatar does nothing.
  - `lib/digipin.dart` is already a complete, 100% offline India Post DIGIPIN encoder/decoder (~4 m × 4 m), **but it is only used inside `OpsIncident` logs**. It is not visible or actionable on map pins, meet points, or share sheets.
- **Recommended Solution (Best UX for 1–8 people):**
  1. **Tap any Avatar (on map or in the member strip)** → opens a compact **Person Action Sheet**:
     - Avatar, name, live distance, compass bearing, GPS accuracy, battery/last updated, and **clickable `DIGIPIN` chip** (e.g., `39J-49L-L8T4`).
     - Actions: **Navigate In-App** · **Google Maps** · **Copy/Share Pin** · **Mute / Solo** · **Nudge**.
  2. **Multi-Person Group Navigation (up to 8 people):**
     - **Option 1 (Default — In-App Tactical Bearing):** Render live curved/dashed vector lines from **Me** to the selected person (or **Meet Point**) directly inside `flutter_map`, with a live top HUD pill (`Rahul · 420 m · NE · 4 min walk`). No app switch, voice never interrupted!
     - **Option 2 (One-Tap "Guide to Meet Point"):** Always show **Meet Point** first in Navigate, with a quick switcher to pick any member.
     - **Option 3 (External Google Maps Multi-Stop):** Pass `origin=me`, `destination=meetPoint` (or farthest person), and optional `waypoints=p1|p2|...` (Google Maps supports up to 9 waypoints) when the user explicitly taps **Open in Google Maps**.
  3. **Clickable, Shareable `DIGIPIN` Everywhere:**
     - Add a `DigipinChip` component usable on: your own pin, every friend's pin, the Meet Point, and Incident cards.
     - **Tap** → copies `XXX-XXX-XXXX` + shows toast.
     - **Share** → shares `https://pintalk.app/pin/39J-49L-L8T4` (or plain text `Meet at DIGIPIN 39J-49L-L8T4`) via Android share sheet.
     - **Paste / Search DIGIPIN** → decode offline via `Digipin.decode()`, drop a pin on the map, and optionally set it as the **Meet Point** or navigate straight to it.

---

### E. Group Mute & Voice Isolation
- **Where:** `lib/talk_screen.dart` (`_wireRoom`, lines 569–612; `_showMembers`, lines 1679–1736).
- **Current Gaps:** All remote participants are heard equally; there is no way to silence background noise from one person or focus solely on a single speaker.
- **How to Implement Cleanly with LiveKit:**
  1. **Per-Member Mute (Local Only):**
     - In the live avatar row (and Member Sheet), tap a member's speaker badge to toggle `participant.audioTrackPublications.firstOrNull?.track?.disable()` / `setVolume(0)` (or unsubscribe with `setSubscribed(false)` to save mobile data!).
  2. **Solo / Voice Isolation Mode ("Hear Only X"):**
     - Long-press or tap **Isolate** on a member → mutes all other remote participants locally and highlights their avatar with a focused teal ring + banner `Listening only to Rahul · Clear`.
  3. **Mic Noise Suppression & Audio Quality:**
     - Enable LiveKit/WebRTC audio capture options (`AudioCaptureOptions(echoCancellation: true, noiseSuppression: true, autoGainControl: true)`).
     - Add a toggle for **Voice Isolation (Noise Filter)** in the active room controls (and optional speakerphone/earpiece/Bluetooth quick switch).

---

### F. Geofencing with Tile38 (`tidwall/tile38`)
- **Goal:** Alert the circle when someone leaves a fixed routine, route corridor, safe place, or circular boundary.
- **Why Tile38 fits well:**
  - In-memory geofence engine with native `SETCHAN` / `SETHOOK` (webhook push on `enter`, `exit`, `inside`, `outside`, `roam`).
  - Supports **Circles** (`WITHIN ... CIRCLE lat lng radius`), **Polygons** (custom zones/ghats/campuses), and **Corridors/Routes** (buffered LineString polygons).
- **Recommended Hybrid Architecture:**

```mermaid
flowchart LR
    Phone["PinTalk App (GPS fix)"] -->|"Periodic fix (only while sharing)"| API["Cloud Function / Lightweight Worker"]
    Phone -->|"Offline / Local Room"| Local["Client Geofence Engine (fallback)"]
    API -->|"SET fleet <uid> POINT lat lng"| T38["Tile38 Server"]
    T38 -->|"SETHOOK webhook (enter / exit / roam)"| Hook["Alert Handler Function"]
    Hook -->|"High-priority FCM data push"| Group["Circle Members (Island + Banner + Sound)"]
```

- **Minimal UI for Geofences:**
  - Long-press map → **Set Meet Point** OR **Create Safe Zone / Geofence** (drag radius slider: `100 m`, `250 m`, `500 m`, `1 km`, or draw route corridor).
  - Visualized on `flutter_map` as crisp translucent polygons/circles with dashed borders.
  - On breach: triggers **Island alert**, subtle haptic + banner (`Priya left Safe Zone · Ghat 1`), and logs to Operations Incident Log if in Ops mode.
- **Hosting Note:** Tile38 is a tiny Go binary (~20 MB RAM). Run it on a small Fly.io / Railway / Cloud Run VM with persistence (`--appendonly yes`) behind an authenticated proxy Cloud Function (never expose Tile38 directly to clients).

---

### G. Dynamic Island Revamp (`IslandOverlay.kt`)
- **Where:** `scripts/native/IslandOverlay.kt` (lines 1–271).
- **Current Problems:**
  - Tears down and rebuilds the entire `WindowManager` view on expand/collapse (`hide()` then `build()`), causing visible flicker and losing gesture continuity.
  - Plain black box + text buttons — no avatars, no speaker waveform, no mute/isolation controls, no swipeable cards.
  - Only appears when leaving the app (even though users want it consistent across the OS and when minimized).
- **Revamp Design (Fluid Card Carousel):**
  - **Single persistent view** with `ValueAnimator` / spring transitions for morphing width, height, and corner radius (no teardown flicker!).
  - **Compact Pill (State 1):**
    - Left: Live speaker avatar / pulsing mic dot.
    - Center: Active room name or compact alert (`Priya left Zone · 240m`).
    - Right: Animated 3-bar audio waveform / distance chip (`420m`).
  - **Expanded Control Deck (State 2 — Horizontal Swipe Cards):**
    - **Card 1 — Live Call:** Avatar cluster, live speaker name, Talk/Mute/Hands-free, **Voice Isolation**, End.
    - **Card 2 — Group Radar (Swipe Left):** Scrollable member avatars with live distances; tap avatar to **Mute / Solo / Navigate**.
    - **Card 3 — Location & DIGIPIN (Swipe Right):** Nearest person / Meet Point bearing arrow, clickable `DIGIPIN`, quick **Navigate**.
    - **Card 4 — Alerts / Geofences:** Recent missed calls, nudges, or geofence exits with one-tap **Ack / Call Back**.
  - **Gestures:**
    - **Tap pill** → smooth expand/collapse.
    - **Horizontal drag (with live translation)** → swipe between cards / rooms with snap physics.
    - **Swipe up** → collapse to pill; **long-press pill** → open PinTalk directly.

---

## 3. Recommended Phased Roadmap

| Phase | Scope | Impact | Effort |
|---|---|---|---|
| **Phase 1: Rock-Solid Calls & Fixes** | `ActiveCallSession` singleton (Back button keeps call alive + Mini Call Pill), fix missed-call live alerts (`actionCallTimeout` + banner + callback), group per-member **Mute** & **Voice Isolation** | Huge (fixes top blockers) | Medium |
| **Phase 2: Visual-First UX & DIGIPIN** | 3-detent draggable `TalkScreen` sheet (75% map), tappable map/list **Avatars** with action sheet, clickable/shareable/searchable **DIGIPIN** chips, in-app bearing vector lines + Google Maps multi-waypoint support, cleaner `HomeScreen` (compact Mode Pill + Live Now strip) | Huge (transforms feel from mock to pro) | Medium |
| **Phase 3: Fluid Dynamic Island** | Refactor `IslandOverlay.kt` into a single animated view with spring morphing, live drag carousel (Call / Group Radar / DIGIPIN Nav / Alerts), speaker waveform, and mute/solo buttons | High (signature differentiator) | Medium–High |
| **Phase 4: Tile38 Geofencing** | Client-side circular/polygon geofence MVP first, then self-hosted Tile38 + webhook Cloud Function for reliable background breach alerts & route corridors | High (especially for Ops & families) | High |

---

## 4. Open Questions Before We Code

1. **Tile38 deployment:** Do you want to build **Phase 4** with a **client-side geofence engine first** (zero server cost, works immediately) and wire Tile38 behind a Firebase Function in parallel, or jump straight to deploying a Tile38 container?
2. **In-App Navigation scope:** Should **In-App Navigate** start as live bearing/distance lines + compass HUD + clickable `DIGIPIN` (free, zero API billing, works offline), or do you also want turn-by-turn road routing (e.g., OSRM / Google Directions API)?
3. **Ecosystem mode switcher:** Are you happy moving `Operations` / `Ride` out of the two top `FULL` cards into a sleek **Mode Pill** in the header (so `Circles` stays clean and visual-first)?
