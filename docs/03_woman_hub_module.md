# 03. Woman Hub Module (persona key: `womenShg`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: stub grid in `lib/screens/persona_landing_screen.dart` (menu in `lib/models/persona_menu.dart`).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §8 (verbatim, as-is); the app renders these labels.

---

**Active scope (frontend-active per `mainfeatures.md` §3.7):**

- [~] **Dashboard** — `GET /v1/women/dashboard`
- [~] **My Business & Management** — `POST/GET /v1/women/businesses`, `GET/PUT/DELETE /v1/women/businesses/{business_id}`, `POST .../pause`, `POST .../resume`
- [~] **Kitchen Garden Planner** — `GET/POST /v1/women/garden-plans`, `PUT /v1/women/garden-plans/{plan_id}`, `GET /v1/women/garden-templates`, `GET/POST /v1/women/garden-crops`, `POST /v1/women/garden-crops/{crop_id}/stage`, `POST .../yield`, `POST .../reminders`
- [~] **Home Enterprise Income** — `GET/POST /v1/women/home-enterprise`, `POST /v1/women/home-enterprise/{line_id}/entries`, `POST .../expenses`, `GET /v1/women/home-enterprise/ledger`, `GET /v1/women/home-enterprise/graph`, `GET /v1/women/home-enterprise/export`

**Out of frontend scope** (not active on the web frontend per `mainfeatures.md` — endpoints kept as wiring references for a later phase, no UI planned now):

- Requirements / Demand Board — `GET /v1/women-hub/businesses`, `GET /v1/women-hub/enquiries`, `POST /v1/women/businesses/enquiries/{enquiry_id}/respond`
- My Orders & Track — `GET /v1/women-hub/orders`, `POST /v1/women-hub/orders/{order_id}/cancel`, seller side `GET /v1/women/businesses/{business_id}/orders`, `POST /v1/women/businesses/orders/{order_id}/status`
- My Seller Store — `POST /v1/women/businesses/{business_id}/products`, `PUT/DELETE .../products/{product_id}`, `GET/POST .../customers`, `POST .../customers/{customer_id}/records`
- Discover Woman Hub Businesses — `GET /v1/women-hub/businesses`, `GET /v1/women-hub/businesses/{business_id}`, `POST .../rate`
- Business Profile / Store — `GET/PUT /v1/women/businesses/{business_id}`
- Post Buy Demand — `POST /v1/women-hub/businesses/{business_id}/enquiries`, `POST /v1/women-hub/businesses/{business_id}/orders`
- Post Requirement — same demand-board endpoints (`/v1/women-hub/enquiries`)
- Chat — enquiry threads (`/v1/women/businesses/{business_id}/enquiries`); generic chat-room endpoints where available

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Women Hub persona tile — pink `#D81B60` on `#FCE4EC`), `images_reference/app_themeimg.jpg` (store/discovery card theme). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** rose/pink accent (`#D81B60` / `#FCE4EC`) drives module CTAs, active states, icon squares and highlight cards; the shared emerald brand header stays unchanged.
- **Dashboard & business cards:** white rounded cards on mint scaffold; pastel icon squares; bilingual labels (Devanagari title + English subtitle).
- **Store / discovery screens:** `app_themeimg.jpg` e-market pattern — search pill, category icon row, yellow promo banner, product cards with rating pill, delivery tag and price.
- **Kitchen Garden Planner:** garden bed cards with crop stage progress bars (sprout → harvest) in green tones, reminder chips.
- **Income ledger:** P&L-style rows with green income / rose expense deltas (matches menu.png Profit & Loss tile `#FB8C00` / `#FFF3E0`).
- **Chat & enquiries:** bottom-sheet threads with rounded bubbles, green send CTA, enquiry status pills (new = amber, replied = green).

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.7)

**Only 4 Woman Hub features are active on the web frontend** — the mobile module scope is trimmed to these:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/womenHub` | Dashboard |
| My Business & Management — home business listing/management | `/womenHub/businesses` | My Business & Management |
| Kitchen Garden Planner | `/womenHub/garden` | Kitchen Garden Planner |
| Home Enterprise Income — income tracking | `/womenHub/enterprise` | Home Enterprise Income |

Out of frontend scope (not active on the web frontend per `mainfeatures.md`; kept in the API checklist above only as wiring references for a later phase): Requirements/Demand Board, My Orders & Track, My Seller Store, Discover Woman Hub Businesses, Business Profile/Store, Post Buy Demand, Post Requirement, Chat.

Theme: rose/pink accent (`#D81B60` / `#FCE4EC`) per the Women Hub persona tile in `images_reference/profile_switch/profile_switch.png`.
