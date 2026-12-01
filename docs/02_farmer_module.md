# 02. Farmer Module (persona key: `farmer`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: `lib/screens/farmer_landing_screen.dart` + `lib/widgets/farmer_all_services_modals.dart`.

---

- [x] **Dashboard** (Farmer Cockpit) — `GET /v1/users/me/dashboard/farmer`, `GET /v1/weather`
- [x] **My Crops** — `GET /v1/farmer/crops`, `PATCH /v1/farmer/crops/{cycle_id}`
- [x] **AI Crop Plan** — `POST /v1/advisory/crop-plan`, `POST /v1/advisory/crop-plan/confirm`, `POST /v1/advisory/sowing-intent`
- [x] **AI Doctor** — `POST /v1/advisory/disease-scan`, `GET /v1/advisory/disease-scans`, `POST /v1/advisory/npk`, `GET /v1/advisory/pest-radar`
- [~] **Rent Machinery** (stub card added)
  - Browse/book: `GET /v1/equipment`, `GET /v1/equipment/{equipment_id}/slots`, `POST /v1/equipment/{equipment_id}/quote`, `POST /v1/equipment/slots/{slot_id}/book`, `POST /v1/equipment/slots/{slot_id}/waitlist`
  - My side: `GET /v1/equipment/my-bookings`, `POST /v1/equipment/bookings/{booking_id}/cancel`
- [x] **My Products** (Sell Produce Lots) — `POST/GET /v1/market/lots`, `GET /v1/market/lots/{lot_id}`, `PUT /v1/market/lots/{lot_id}`, `POST /v1/market/lots/{lot_id}/submit-for-review`, `POST /v1/market/lots/{lot_id}/mark-sold`, `POST /v1/market/lots/{lot_id}/relist`, `GET /v1/market/lots/{lot_id}/offers`, `POST /v1/offers/{offer_id}/accept`, `POST /v1/offers/{offer_id}/reject`
- [~] **Vyapari Requirement** (stub card added)
  - `GET /v1/broker/buyer-requirements` (browse demands), respond via deals: `GET /v1/farmer/deals`, `POST /v1/farmer/deals/{deal_id}/accept`, `POST /v1/farmer/deals/{deal_id}/respond`, `GET/POST /v1/farmer/deals/{deal_id}/messages`
- [~] **Rent Land** (stub card added)
  - Browse: `GET /v1/land/requirements/browse`, `POST /v1/land/requirements`, `GET /v1/land/requirements/mine`, `POST /v1/land/requirements/{requirement_id}/respond`
  - Lease flow: `POST /v1/land/lease-requests`, `GET /v1/land/lease-requests/mine`, `GET /v1/land/leases`, `POST /v1/land/leases/{lease_id}/payments`
- [~] **My Connections** (stub card added)
  - `GET /v1/farmer/deals`, `GET /v1/users/me/follows`, chat rooms via `POST /v1/broker/deals/{deal_id}/chat-room`
- [x] **Mandi Prices** — `GET /v1/mandi/live`, `GET /v1/mandi/live/filters`, `POST /v1/mandi/live/refresh`, `GET /v1/mandi/prices`, `GET /v1/mandi/prices/history`, `GET /v1/mandi/compare`, `GET /v1/mandi/forecast`, `GET/POST /v1/mandi/watchlist`
- [~] **Book Vehicle** (stub card added)
  - `POST /v1/transport/fare-estimate`, `POST/GET /v1/transport/bookings`, `GET/PATCH /v1/transport/bookings/{booking_id}`, `GET /v1/transport/bookings/{booking_id}/pod-otp`, `POST /v1/transport/bookings/{booking_id}/confirm-delivery`

---

## App Design & Theme

Reference image: `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png`. Shared tokens: `docs/12_app_design_theme.md`.

- **Header:** emerald gradient (`#2E7D32 → #388E3C → #43A047`, bottom radius 28) with brand leaf + `Agrovercity`, `● Live Data` pulse badge (`#00E676`), circular farmer avatar, notification bell with red badge, `EN / HI / MR` switcher.
- **Search:** full-width white pill — placeholder "Search farming services, crops, pests..." with mic icon.
- **Promo carousel:** auto-advancing `PageView` banners (crop advisory orange-yellow, seeds discount, live mandi ticker) with active-pill page dots.
- **All Services 3×2 pastel grid:** rounded 18 px cards, circular icon + label — Crop Health (mint), Market Prices (peach), Weather Advisory (sky), Soil Testing (sand), Agri Loans (gold), Government Schemes (rose).
- **Bottom nav (sculpted):** `Switch Persona` (left) | floating circular green **AI Bot** FAB with sparkles (center notch) | `All Tools` (right).
- **Module tiles** follow the same pastel-card language: Rent Machinery (sky / tractor), Vyapari Requirement (peach), Rent Land (mint / teal), My Connections (lavender), Book Vehicle (blue), Mandi Prices (gold `#FFF8E1` with green/red rate deltas).
- **Stub cards** keep the grid card but show a "Coming Soon" bottom sheet with the emerald gradient CTA disabled until wired.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.1)

The web **Farmer Menu** is the canonical options list — the mobile farmer landing grid mirrors it 1:1:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard (farmer cockpit) | `/farmer` | Farmer Cockpit |
| My Crops — crop records | `/farmer/crops` | My Crops |
| AI Crop Plan | `/farmer/crop-plan` | AI Crop Plan |
| AI Doctor | `/farmer/crop-doctor` | AI Crop Doctor |
| Rent Machinery — rental browse/booking | `/farmer/equipment` | Rent Machinery (stub) |
| My Produce — produce lots | `/farmer/lots` | My Products / Sell Produce Lots |
| Vyapari Requirements — buyer demands board (incl. industrial applications tab) | `/farmer/demands` | Vyapari Requirement (stub) |
| Rent Land — farmland leasing browse | `/farmer/land` | Rent Land (stub) |
| My Connections — trade connections | `/farmer/connections` | My Connections (stub) |
| Mandi Prices | `/farmer/mandi` | Mandi Prices |
| Book Vehicle — transport booking + detail/tracking | `/farmer/transport`, `/farmer/transport/:id` | Book Vehicle (stub) |

**Routed extras (active on web, outside the sidebar menu):** Agri Export desk — export opportunities, my export applications, export connections, export readiness (`/farmer/export/*` tabs); Post to Buyers (`/farmer/post-to-buyers`); Coins page (`/farmer/coins`).

The farmer also sees the shared Ecosystem Hubs (§2.3, see `docs/01`). Theme per `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png` — emerald gradient header, pastel 3×2 grid, AI Bot FAB.
