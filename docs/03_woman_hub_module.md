# 03. Woman Hub Module (persona key: `womenHub` — canonical web ID; the app roster currently uses `womenShg`, see `gapmodule0.md`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Woman Hub (`/womenHub*`) must be mirrored 1:1 — verbatim labels per `docs/13` §8, same dialogs and API calls. Scope = the 4 features below (`mainfeatures.md` §3.7).

> **Persona activation (fixed 2026-12-08):** the app roster key is `womenShg`; the server profile type is **`womenHub`**. `ApiService.serverProfileType` now maps `womenShg→womenHub` (the miss made `POST /v1/users/me/profiles` return **422 `INVALID_PROFILE_TYPE`**), and `switchPersona` passes exact app keys through untouched. Regression cover: `test/persona_switch_routing_test.dart`.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: the `womenShg` persona tile opens **`WomanHubLandingScreen`** (`lib/screens/woman_hub/woman_hub_landing_screen.dart`, 2026-12-07) — the persona home reuses the **Farmer landing layout end-to-end** (`farmer_landing_screen.dart`): shared emerald brand header (Live Data pill, language chip, avatar → profile, notifications, ProfileCompletionBadge, search pill), promo banner carousel + dots, **All Services** header + See-all sheet, service-card grid of the **4 canonical tiles** (`lib/models/persona_menu.dart`, docs/13 §8 verbatim) opening the dedicated web-parity pages under `lib/screens/woman_hub/` (Live Hub / Khata / 5-Stage / P&L badges, rose `#D81B60` accents), a **My Woman Hub Profile** context card (AgriCoins + live `GET /v1/women/dashboard` businesses/active + monthly profit + location), and the sculpted bottom nav — **Switch Persona** (profile switcher; farmer → FarmerLandingScreen, other personas → PersonaLandingScreen), floating **AI Bot** (assistant sheet), **All Tools** (ecosystem menu sheet). `HomeScreen` routes `womenShg` here; the farmer/persona landings' switch callbacks route back. The 8 old out-of-scope stub tiles (demand board, orders, store, chat…) were removed per the "Out of frontend scope" list below. Dev routes: `/#/woman-hub`, `/#/wh-businesses`, `/#/wh-garden`, `/#/wh-enterprise`. Playwright suite: `test_woman_hub.py` (live CRUD cycles). Widget suites: `test/woman_hub_test.dart` (8 tests — dashboard calendar/stage-chips/khata/reminders + zero states, businesses list/pause/empty, garden advance-stage/mark-done/empty, enterprise totals/ledger/graph/empty) + `test/woman_hub_landing_test.dart` (5 tests — farmer-layout rendering with live dashboard values, card navigation, See-all sheet, All Tools menu, AI Bot sheet).
> **2026-12-15 reliability pass:** create forms start **empty** with per-field trilingual hints (business/product/customer forms; required fields validate on Save), and the businesses list renders the shared `LoadErrorState` (message + Retry) on load failure instead of a silent empty screen — `ApiService.lastLoadError('women.businesses')`, 8 s `listTimeout` (pattern in docs/02 intro).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §8 (verbatim, as-is); the app renders these labels.

---

**Verification (2026-12-07):** live swagger sweep — all 8 user-facing GETs 200 with the exact payload shapes the pages parse (`/v1/women/{dashboard, businesses, garden-crops, garden-templates, home-enterprise, home-enterprise/ledger, home-enterprise/graph}` + pause→resume cycle `active→paused→active`). Playwright `test_woman_hub.py` **46/46** (dashboard 16 checks, garden live cycle, business+products+customers+records+pause/resume/delete live cycle, enterprise line/entry/expense/ledger/graph/export, zero JS errors) after harness hardening (polling `fill_field`, `tap_when`/`wait_gone`, resume-button wait, delete-dialog business-name guard, pre-run QA cleanup) and one app fix: `_sendJson` 12 s timeout + `TimeoutException`→`ApiException` (raw timeouts escaped the pages' `on ApiException` catches as unhandled JS errors). Widget suite `test/woman_hub_test.dart` 8/8; full `flutter test` 90/90; `flutter analyze` clean.

---

**Active scope (frontend-active per `mainfeatures.md` §3.7) — all 4 implemented at web parity:**

- [x] **Dashboard** — `WomanHubDashboardPage` (`/womenHub` `DashboardView` parity): Indian calendar header (live Śaka label — **2026-12-19: tappable, opens `IndianCalendarPage` with today's full details + the full Śaka year**), **Kitchen garden growth stages** (Sowing · Sprout · Vegetative · Flowering · Harvest chips with counts + recent crops + "Open garden planner" link), **Total business** / **Enterprise profit total** cards (cross-links), **Customer khata** grid (Total revenue / Total profit / Cash received / Remaining payment — paise÷100), **Reminders (water / fertilizer)** with days-left — `GET /v1/women/dashboard`
- [x] **My Business & Management** — `MyBusinessesPage` + per-business detail (`/womenHub/businesses` `MyBusinessesView` parity): businesses list with debounced "Search my businesses…", status chips (Active/Paused), **Pause/Resume** (`POST …/{id}/pause|resume`), **Edit**, **Delete** (confirm); business form (Business name*, Category "e.g. tiffin/dabba service, tailoring, pickle-papad", description, Service area, Working days "Mon-Sat", Working time "8:00-18:00", photo upload via the shared camera + gallery chooser → `/v1/uploads`, 2026-12-19) → `POST/PUT /v1/women/businesses[/{id}]`; detail page: **Products (N)** CRUD (name*, Price ₹→paise, Stock) and **Customers (N)** khata (search "by name, phone or area…", name*/phone/area/note CRUD) with per-customer **records** (Sale / Payment received, date, amount ₹→paise, cost ₹ for sales, note; edit/delete) — feeds the dashboard khata totals
- [x] **Kitchen Garden Planner** — `GardenPlannerPage` (`/womenHub/garden` `GardenPlannerView` parity): crops with the exact 5-stage tracker (sowing → sprout → vegetative → flowering → harvest, one-tap **Advance Stage** → `POST …/{id}/stage`), add/edit/delete crops (Crop name* "spinach, methi, tomato…", Nutrition tag, Season), **water / fertilizer reminders** (due-date picker → `POST …/reminders`, **Mark done** → `POST …/reminders/{rid}/done`), **Log yield** (`POST …/yield`), garden templates section (empty server-side today) — `GET /v1/women/garden-crops`, `GET /v1/women/garden-templates`. **2026-12-19 (user decision):** the Śaka **Indian-calendar banner line was removed** from this page — the server still returns `calendar` in the garden-crops payload; the page simply no longer renders it (app-only deviation; the **Woman Hub Dashboard keeps its own calendar card**, and the reminder due-date picker is untouched)
- [x] **Home Enterprise Income** — `EnterpriseIncomePage` (`/womenHub/enterprise` `EnterpriseIncomeView` parity): product lines (Product* "pickle, papad, ghee…", Quantity "20 jars", Price ₹, Monthly profit ₹ → paise), per-line **Monthly entry** (month, Revenue ₹, Cost ₹ → "profit = revenue − cost") and **Add expense** (note "jars & labels", Amount ₹ — server requires `month`, sent automatically; delete), **Ledger** with From/To + Apply (`GET …/ledger`), 4-tile totals (Revenue/Cost/Expenses/Total profit), **Profit graph (last 6 months)** (`GET …/graph`) — **2026-12-19 (user decisions): the graph card has its own From/To + Apply filter** (the graph endpoint ignores from/to, probed live — the filter slices the loaded monthly buckets client-side, gapmodule0 #38), and **Export Ledger produces a PDF** — generated in-app by the pure-Dart writer `lib/utils/ledger_pdf.dart` (title, range, generated date, Product · Month · Revenue · Cost · Expenses · Profit table + totals; poppler-validated; saved via the native Save-to-Downloads dialog as `home-enterprise-ledger[-from][-to].pdf`; the server export endpoint is CSV-only with no PDF route — the old CSV client was removed, gapmodule0 #38) — `GET/POST /v1/women/home-enterprise*`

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
