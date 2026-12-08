# 08. Equipment Owner Module (persona key: `equipmentOwner`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Equipment Owner console (`/equipment*` — Dashboard, My Equipment, Equipment Schedule, Booking Request (singular, verbatim), Progress Status) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.5.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: **`EquipmentOwnerLandingScreen`** (`lib/screens/equipment/equipment_owner_landing_screen.dart`) — the Farmer landing layout end-to-end (emerald header + search, banner carousel, All Services grid of the 5 canonical tiles + a Maintenance & TDS cell, live "My Equipment Desk" context card from `GET /v1/equipment/owner/dashboard`, bottom nav Switch Persona · AI Bot · All Tools), purple `#7B1FA2` accents. Routed from `HomeScreen` + ALL persona-switch callbacks (the `equipmentOwner` branch added to the farmer/WH/AMS/landlord/transporter/vyapari landings' switchers).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §6 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `EquipmentDashboardPage`: machines/out-now/pending tiles, earnings card (weekly income, next payout, damage claims, utilization, next service, TDS), maintenance list with the 402 Pro degrade message — `GET /v1/equipment/owner/dashboard`, `analytics` + `maintenance` (402 → degrade, E1-E3), `tds-statements` (E17)
- [x] **My Equipment** — `MyEquipmentPage`: fleet cards (model, type, hourly/daily rate, location, availability), add/edit machine (`POST|PUT /v1/equipment` — name/type/hourlyRate 422-required), pricing-rules dialog (`PUT .../pricing-rules`) — E4-E6
- [x] **Equipment Schedule** — `EquipmentSchedulePage`: machine picker + slot cards (green booked / grey open, times, booked-by) via `GET /v1/equipment/{id}/slots` (reuses the farmer module's `getEquipmentSlots`, 7b — not duplicated) — E7
- [x] **Booking Request** (singular, verbatim) — `EquipmentBookingRequestsPage`: merged owner/requests + bookings/pending (deduped), Approve / Counter (`{revisedRateRupees, reason?}`) / Reject-with-reason — E8-E11
- [x] **Progress Status** — `EquipmentProgressStatusPage`: jobs (approved/in-progress) with execution status update (`POST .../execution {jobStatus, notes?, hoursLogged?, acresCovered?}`), check-in (`{lat,lng}`), invoice view, booking chat (`GET .../chat-room` → `ChatThreadPage`), damage-claim cards (add/resolve, rose accent) + TDS row — E12-E17
- Supporting: damage claims `GET/POST /v1/equipment/owner/damage-claims`, `POST .../resolve`; TDS `GET /v1/equipment/owner/tds-statements` — wired in-flow per the parity note (not separate menu entries)

---

## Implementation Notes (2026-12-08)

- **API methods E1-E17** in `api_service.dart` (equipment block after the vyapari V-block). Reuse over duplication: machine slots reuse the farmer module's `getEquipmentSlots` (7b) — same signature, not re-created.
- **Live server truths (curl-verified on `65.20.92.22:8000`, dev equipmentOwner account):** `owner/dashboard`, `owner/fleet`, `owner/requests`, `bookings/pending`, `owner/damage-claims`, `owner/tds-statements` all 200 with real envelopes; `owner/maintenance` + `owner/analytics` → **402 ENTITLEMENT_EXCEEDED** (free plan — degrade to an honest Pro note, no crash); `/v1/equipment/my-bookings` → **403 FORBIDDEN_ROLE** for owners (renter-side view — not used); `POST /v1/equipment` → 422 without `{name, type, hourlyRate}` (client mirrors the same required fields); execution GET on an unknown booking → domain `BOOKING_NOT_FOUND`.
- **Tests:** `test/equipment_owner_landing_test.dart` (5) + `test/equipment_owner_module_test.dart` (7) — MockClient per endpoint; approve/reject POST paths + reject body asserted; 402-degrade rendered. **Live Playwright suite** `test_equipment_owner.py` (16 checks ×2 — dashboard cards, fleet board, add-form guard, schedule board, requests board, progress/claims/TDS; dev routes `/equipment-*` render lang=mr).
- Home parity: switching to Equipment Owner from ANY persona landing (farmer/WH/AMS/landlord/transporter/vyapari) closes the switcher and lands on the farmer-layout home — regression `test/equipment_owner_switch_test.dart` (6 tests, all green).
- Full suite 192/192, `flutter analyze` clean.

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Equipment owner persona tile — purple `#7B1FA2` on `#F3E5F5`), `images_reference/app_themeimg.jpg` (Vehicles category icon). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** purple accent (`#7B1FA2` / `#F3E5F5`) for fleet, bookings and earnings highlights; shared emerald brand header.
- **Fleet cards:** white rounded cards — equipment icon in lilac pastel square, model + year, hourly/daily rate, availability toggle, pricing-rules chip.
- **Schedule:** slot calendar with green booked / grey open slots; maintenance banner in amber.
- **Booking requests:** request cards with farmer avatar, dates, acreage, and `Approve / Counter / Reject` action row (green gradient / outlined / rose text).
- **Progress status:** execution timeline with check-in photo thumbnails, invoice row with PDF download, damage-claim card in rose accent (`#FCEEEF`).

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.5)

The web **Equipment Owner** menu defines the active options — mobile persona grid mirrors it (exactly these 5):

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/equipment` (alias `/equipmentOwner`) | Dashboard |
| My Equipment — machine registry | `/equipment/machines` | My Equipment |
| Equipment Schedule — availability calendar | `/equipment/availability` | Equipment Schedule |
| Booking Request — incoming rental requests (canonical label is singular) | `/equipment/requests` | Booking Request |
| Progress Status — job tracking | `/equipment/jobs` | Progress Status |

Damage-claim / settlement / contract endpoints in the checklist above back the Progress Status screen (in-flow, not separate menu entries).

Theme: purple accent (`#7B1FA2` / `#F3E5F5`) per the Equipment Owner persona tile in `images_reference/profile_switch/profile_switch.png`.
