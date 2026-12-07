# 06. Transporter Module (persona key: `transporter`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Transporter console (`/transporter*` — Dashboard cockpit tabs Load Board / Live Trips / Bilty / Trip P&L, Trip Detail, Vehicles & Drivers, Booking Requests, My Connections; deep-link-only: Compliance, Profile, Ratings, Ads, Diary) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.3 (note the transporter menu exception: My Diary, Ads & Promotions and Ratings & Reviews are hidden from its menu).

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §4 (verbatim, as-is); the app renders these labels.

---

- [~] **Dashboard** (cockpit with 4 tabs: **Load Board**, **Live Trips**, **Bilty**, **Trip P&L** + Trip Detail view) — `GET /v1/users/me/dashboard/transporter`, `GET/PUT /v1/transport/profile`
- [~] **Vehicles and Drivers** — `GET/POST /v1/transport/vehicles`, `GET /v1/transport/vehicles/my`, `PUT/DELETE /v1/transport/vehicles/{vehicle_id}`, `PUT /v1/transport/vehicles/{vehicle_id}/availability`, `POST /v1/transport/vehicles/{vehicle_id}/location`, `GET /v1/transport/vehicles/{vehicle_id}/calendar`
- [~] **Booking Requests** — `GET/POST /v1/transport/bookings`, `GET/PATCH /v1/transport/bookings/{booking_id}`, `POST .../accept`, `POST .../reject`, `GET .../pod-otp`, `POST .../verify-pod-otp`, `POST .../confirm-delivery`
- [~] **My Connections** — trade/transport connections (shared connections surfaces)
- Supporting (loads/bidding): `POST /v1/transport/loads/{load_id}/accept-bid`, `POST /v1/transport/fare-estimate`
- Deep-link only (active routes, not menu entries per `mainfeatures.md` §3.3): Compliance, Profile, Ratings, Ads, Diary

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
