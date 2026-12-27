# Release and monetisation plan

## Blockers before a store release
- Signing: the workflow builds an APK with no release key of yours. Play needs a signed app bundle (`.aab`).
- Account deletion: Play requires an in-app flow + server cleanup for apps with accounts.
- Crash reporting and block/report controls for other users.
- Background location and "display over other apps" need Play declarations and prominence disclosures.
- Commercial map tile provider (replacing free OpenStreetMap tiles) and iOS parity.

## Revenue model (proposal)
- **Free (Core + Solo):** 1:1 and small circles (up to 4), PTT, live pins, meet point, basic quick calls.
- **Pro Rider / Club:** larger groups, Ride SOS + trip summary + saved history.
- **Operations / Event Pass (B2B / GovTech):** per-event or per-seat pass with role tags, zone/ghat check-ins, crowd-level tracking, live incident log + CSV export, QR onboarding.
- Before pricing: measure voice and data cost per active hour on LiveKit.

## Ecosystems
1. **Done (Operations — Field & crowd teams):**
   - Tactile UI primitives (`lib/ui/tactile.dart`) using existing `AppColors`.
   - Role tags (`Lead`, `Ghat`, `Medical`, `Traffic`, `Volunteer`).
   - Zone / Ghat check-in sheet with `Low / Med / High` crowd level.
   - Live incident & call log synced over LiveKit `ops` topic + local persistence, with **All / Open / SOS** filter, **Ack / Resolve**, and **Copy CSV**.
   - **Hold-for-SOS** button and ink-stamp alert toast.
2. **Done (Ride — Cyclists, bikers, runners/walkers/trekkers):**
   - Ride style picker (`Cycling`, `Motorbike`, `Run / Trek`).
   - Live **Start / Pause / Resume** ride strip with elapsed time, distance (km), and speed (km/h).
   - **Hold-for-SOS** broadcasting GPS + ride distance to the group.
   - **Trip Summary** sheet with avg/top speed, call/SOS counts, and one-tap **Copy Summary**.
3. **Next:** Store readiness (Delete Account, Block/Report, Crashlytics, signed `.aab`), Firestore persistence for Operations logs, Event Managers command view, and hybrid Cloudflare Workers + D1 + R2 backend for B2B scale.
