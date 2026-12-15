# 06. Transporter Module (persona key: `transporter`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Transporter console (`/transporter*` — Dashboard cockpit tabs Load Board / Live Trips / Bilty / Trip P&L, Trip Detail, Vehicles & Drivers, Booking Requests, My Connections; deep-link-only: Compliance, Profile, Ratings, Ads, Diary) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.3 (note the transporter menu exception: My Diary, Ads & Promotions and Ratings & Reviews are hidden from its menu).

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: **`TransporterLandingScreen`** (`lib/screens/transporter/transporter_landing_screen.dart`) — the Farmer landing layout end-to-end (emerald header + search, banner carousel, All Services grid of the 4 canonical tiles, live My Transporter Profile card from `GET /v1/transport/profile` with edit via `PUT`, bottom nav Switch Persona · AI Bot · All Tools), blue `#0288D1` accents. Routed from `HomeScreen` + ALL persona-switch callbacks (farmer/WH/AMS/landlord/persona-landing/transporter — the transporter branch was added to the four other landings' switchers 2026-12-08 after the "switch persona → generic stub" report; regression suite `test/transporter_switch_routing_test.dart`, 4 tests). **Phase 1 (2026-12-08):** Dashboard + Vehicles and Drivers. **Phase 2 (2026-12-08):** Booking Requests + My Connections — all 4 surfaces live. The web "Profile" deep-link surface is the editable profile card on the landing (`PUT /v1/transport/profile`).
> **2026-12-15 reliability pass:** create forms start **empty** with per-field trilingual hints (vehicle/driver form, fare-estimate distance — the web's 100 is now a hint), and the vehicles list renders the shared `LoadErrorState` (message + Retry) on load failure instead of a silent empty screen — `ApiService.lastLoadError('transporter.vehicles')`, 8 s `listTimeout` (pattern in docs/02 intro).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §4 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** (web `/transporter` parity rebuild 2026-12-14 — 4 tabs: **Load Board (Auction)**, **Active Trips** (My Trips & Bookings), **Bilty Generator**, **Trip P&L**) — `TransporterDashboardPage` + `TransporterTripDetailPage` (`/transporter/trips/:id` parity: booking summary, status timeline, assign driver, digital bilty, trip P&L expenses, POD OTP). **Load Board (Auction)**: stat cards Trips Completed / Gross Revenue / Platform Commission (₹0) / Est. Net Profit — client-side from completed bookings (`/analytics` is 402 on the free plan, same reason the web computes them); **Trip Calendar — Next 7 Days** (+ Renew in Fleet →); **Fare Estimate** (vehicle-type select from the rate card `GET /v1/transport/vehicles` — empty: "No vehicle types on the rate card" — + distance km → `POST /v1/transport/fare-estimate` → Total + breakdown); **Fare Trends** (`GET /v1/transport/fare-trends`; empty: "No fare trend data for your routes yet."); **Live Freight Load Board (Auction Bids)** (loads + my bids + withdraw). **Active Trips** = My Trips & Bookings. **Bilty Generator** = delivered/completed trips only. **Trip P&L** = the 4 stat cards + **Completed Trips — Fare Record** ("Fare collected directly from the farmer · platform fee ₹0"). Endpoints: `GET /v1/transport/dashboard`, `GET /v1/transport/loads[?status=]` + `/matched` + `/my-bids`, `POST /v1/transport/loads/{id}/bid` + `.../bids/{bidId}/withdraw`, `GET|POST /v1/transport/vehicles` (catalog T19) + `/fare-estimate` (T20) + `/fare-trends` (T21), `GET /v1/transport/bookings` (11c) + `GET /v1/transport/bookings/{id}` (11d), `GET .../pod-otp` (11e) + `POST .../verify-pod-otp` + `POST .../confirm-delivery` (11f), `GET .../bilty` + `GET .../receipt`, `GET|POST .../expenses`, `GET|PUT /v1/transport/profile` (the wallet-ledger block was removed with the web-parity rebuild; `/ledger/mine` stays available in the API)
- [x] **Vehicles and Drivers** — `TransporterVehiclesPage` (Vehicles | Drivers tabs; vehicle cards with number-plate chip, capacity, per-km rate, availability pill, driver row; add/edit/delete; next-7-day availability picker; driver add). Endpoints: `GET|POST /v1/transport/vehicles`, `GET /v1/transport/vehicles/my`, `PUT|DELETE /v1/transport/vehicles/{vehicle_id}`, `PUT .../availability {availableDates[]}`, `POST .../location`, `GET|POST /v1/transport/drivers`
- [x] **Booking Requests** — `TransporterBookingRequestsPage` (`/transporter/inbox` parity rebuild 2026-12-14): **Farmer Booking Requests (N)** header with the live count; filter bar — **Crop** (text), **Pickup contains**, **Drop contains**, **All vehicle types** (rate-card select with "Any suitable vehicle"), date (mm/dd/yyyy picker), **Urgent only** checkbox, **Filter** / **Reset** (client-side over `GET /v1/transport/loads`); the verbatim empty trio ("No farmer booking requests match these filters right now." / "Inbox zero" / "New booking requests from farmers will appear here for accept/reject."); Urgent / **Direct request** chips, "Chat unlocks after you accept", Accept sheet (accept & open trip / chat) + **Confirm Reject** reason dialog; **Load Templates** section (list + **New Template** sheet — name, pickup, drop, crop, weight, usual fare, vehicle type, packaging (Gunny Bags default), notes → `POST /v1/transport/load-templates`; one-tap **repeat** → `.../repeat {pickupDate}`; delete). The old status-bucket pills (All/New/Active/Delivered/Closed) were replaced by the web filter bar. Endpoints: `GET /v1/transport/loads`, `GET|POST /v1/transport/load-templates[/{id}[/repeat]]`, `GET /v1/transport/vehicles` (catalog), `POST /v1/transport/bookings/{id}/accept|reject {reason}` (T8-T10), one-tap farmer chat (POST `/v1/chat/direct {bookingId}` → `ChatThreadPage`)
- [x] **My Connections** — `TransporterConnectionsPage` (`/transporter/connections` parity): counterparties derived from bookings (deduped, newest first) with chat-in-one-tap + the account's chat rooms (`GET /v1/chat/rooms`) with unread badges → `ChatThreadPage` (T18). Note: `GET /v1/transport/directory` is 403 FORBIDDEN_ROLE for this persona (farmer-side browse) — not used
- Supporting (loads/bidding): `POST /v1/transport/loads/{load_id}/accept-bid` is the **farmer-side** MPIN-gated accept of a transporter's bid (existing 11m) — the transporter side bids via `POST .../bid`; `POST /v1/transport/fare-estimate` exists (11a) but booking creation is farmer-side, so no transporter UI
- Deep-link only (active routes, not menu entries per `mainfeatures.md` §3.3): Compliance, Profile (covered by the landing profile card), Ratings, Ads, Diary — not built, per the menu exception

---

## Implementation Notes (2026-12-08 — phases 1 + 2; web dashboard + inbox parity rebuild 2026-12-14)

- **Web parity rebuild (2026-12-14):** Dashboard and Booking Requests were rebuilt to `TransporterHome.tsx` / `JobInboxView.tsx` per the user's enumerated list — tab labels Load Board (Auction) / Active Trips / Bilty Generator / Trip P&L; the Load Board tab gained the client-side stat cards (Trips Completed / Gross Revenue / Platform Commission ₹0 / Est. Net Profit — the web computes these from completed bookings because `/analytics` is 402 on the free plan), **Trip Calendar — Next 7 Days** (+ Renew in Fleet →), **Fare Estimate** (`POST /v1/transport/fare-estimate`, rate-card select → "No vehicle types on the rate card" when empty, distance default 100) and **Fare Trends** ("No fare trend data for your routes yet."); Bilty Generator restricted to delivered/completed trips; Trip P&L = stat cards + **Completed Trips — Fare Record** (the wallet-ledger block was removed — not on the web dashboard). Booking Requests: "Farmer Booking Requests (N)" + the web filter bar (Crop · Pickup contains · Drop contains · All vehicle types · date · Urgent only · Filter/Reset — replacing the old bucket pills) + the verbatim empty trio + **Load Templates** (New Template sheet, one-tap repeat, delete). New APIs **T19-T25** (vehicle catalog, fare-estimate, fare-trends, load-templates CRUD + repeat) — all swagger-verified and live-probed 200 on the dev transporter account. Known deviation: the web inbox distinguishes open-board loads ("Apply for Load" bid) from direct requests (vehicle → MPIN → "Accept & Assign Vehicle"); the app keeps its existing accept/reject endpoints for both (recorded here, not rebuilt in this pass).
- **API methods** `T1-T25` in `api_service.dart` (transporter block after the landlord L-methods). Reads degrade to `[]`/`{}` (402 analytics-style gates, offline); writes throw `ApiException` and render **inline inside the open dialog** (toasts behind open dialogs are invisible — same lesson as docs/05).
- **Reuse over duplication:** bookings reads, pod-otp, confirm-delivery and loads accept-bid already existed as the farmer module's `11c/11d/11e/11f/11m` — the transporter pages reuse them (renumbering kept: T6/T7 bidding, T8-T10 booking decisions, T11 verify-pod-otp, T12-T13 bilty/receipt, T14 expenses, T15 ledger, T16 vehicles, T17 drivers, T18 chat rooms/direct, T19 catalog, T20 fare-estimate, T21 fare-trends, T22-T25 load templates).
- **Live probes (dev transporter account):** all core GETs 200 (`/dashboard`, `/loads`, `/vehicles/my`, `/drivers`, `/bookings`, `/ledger/mine`, `/profile {profile, stats}`, `/vehicles` catalog, `/fare-trends`, `/load-templates`); `POST /fare-estimate {vehicleType:"Tractor Trolley", distanceKm:100}` → 200 `{totalFare: 4000, baseFare: 1000, distanceFare: 3000, loadingLabor: 300, tollEstimate: 170, …}`; `/v1/transport/analytics` → 402 ENTITLEMENT_EXCEEDED (free plan — the dashboard stats are computed client-side like the web); `/v1/transport/directory` → 403 FORBIDDEN_ROLE (not used).
- **Widget tests:** `test/transporter_landing_test.dart` (7) + `test/transporter_module_test.dart` (8) + `test/transporter_phase2_test.dart` (6) — MockClient per-endpoint; bid/accept/reject/chat/template POST bodies asserted; fare-estimate result card, calendar, trends-empty and P&L fare-record assertions. Full suite 255/255, `flutter analyze` clean.

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Transporter persona tile — blue `#0288D1` on `#E1F5FE`), `images_reference/app_themeimg.jpg`. Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** blue accent (`#0288D1` / `#E1F5FE`) for fleet, trips and tracking UI; shared emerald brand header.
- **Vehicle cards:** white rounded cards — truck icon in sky pastel square, number-plate chip, capacity, availability toggle (green pill), driver row with avatar.
- **Bookings:** status timeline (Requested → Accepted → In Transit → Delivered) with blue progress dots; POD OTP entry styled like the 4-digit MPIN field (obscured + eye toggle).
- **Fare estimate:** card with yellow highlight on the amount (promo-banner language), route summary row, `Confirm Booking →` emerald gradient CTA.
- **Calendar:** vehicle availability month view with green booked / grey free day cells.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.3)

The web **Transporter** menu defines the active options — mobile persona grid mirrors it:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard cockpit — tabs: **Load Board** (available loads), **Live Trips** (active trip management), **Bilty** (digital consignment notes), **Trip P&L** (per-trip profit & loss) | `/transporter` (`/loads`, `/trips`, `/bilty`, `/settlements` as tab routes) | Dashboard with 4 tabs |
| Trip Detail view | `/transporter/trips/:id` | Trip detail sheet |
| Vehicles and Drivers — fleet management | `/transporter/fleet` | Vehicles and Drivers |
| Booking Requests — job inbox | `/transporter/inbox` | Booking Requests |
| My Connections | `/transporter/connections` | My Connections |

**Deep-link only** (active routes, not in the menu): Compliance, Profile, Ratings, Ads, Diary — and per §2.3 the transporter's ecosystem menu hides My Diary, Ads & Promotions, Ratings & Reviews.

Theme: blue accent (`#0288D1` / `#E1F5FE`) per the Transporter persona tile in `images_reference/profile_switch/profile_switch.png`.
