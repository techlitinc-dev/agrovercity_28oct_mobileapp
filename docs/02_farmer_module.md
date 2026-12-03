# 02. Farmer Module (persona key: `farmer`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: `lib/screens/farmer_landing_screen.dart` — every feature tile pushes a **dedicated page** under `lib/screens/farmer/` (shared scaffold: `farmer_page_common.dart`). Bottom-sheet modals were replaced by pages in the Dec-2026 parity pass; dev routes exist in `lib/main.dart` (`/#/rent-machinery`, `/#/vyapari-requirements`, …).

**Labeling (mandatory):** all feature names below use the website's exact labels from `docs/13_web_canonical_labels.md` (`navItems.ts` verbatim) — bilingual forms included. The app must render these labels as-is; current app page names are noted where they still differ.

---

- [x] **Dashboard** (Farmer Cockpit) — `FarmerCockpitPage` — web `/farmer` (`FarmerHome`) parity
  - Identity badge + telemetry pills: `GET /v1/users/me/dashboard/farmer`, `GET /v1/weather`
  - **Overview cards** (web FarmerHome): Active Lots → "My Lots" (Post & manage produce listings → `MyProducePage`), Mandi Rates → "N Commodities" live count ("Vyapari buying rates · tap for government prices" → `MandiPricesPage`), Booked Transport → "Book a Vehicle" (Post demand & compare transporter offers → `BookVehiclePage`), Coins & Rewards → live balance ("Redeemable on Agri Market" → `CoinsPage`)
  - **Quick actions**: AI Crop Doctor (Scan leaf & disease), Post Crop Lot (Sell direct to buyer → `MyProducePage`), Book a Vehicle (Demand & transporter applications), Rent Yantra (Tractor & rotavator → `RentMachineryPage`), Farm Diary (P&L & cashbook → `FarmDiaryPage`)
  - **Buyers Are Looking For Your Crops**: top-3 from `GET /v1/demands/matches` (browse fallback) — crop · qty · up to ₹/unit · buyer · district · neededBy → `VyapariRequirementsPage`
  - **Nearby Mandi Live Rates**: top-3 vyapari rates (commodity, mandi • variety, modal ₹/q, trend %) + "Full Analytics →"; empty state when the board is unseeded (currently is)
  - **Today's Farm Action**: "N/M Done" counter + five newest tasks from `GET /v1/dashboard/home` (`/v1/tasks/today` fallback); checkbox → `POST /v1/tasks/{task_id}/done`, dismiss X → `POST /v1/tasks/{task_id}/dismiss` (KYC-upload tasks like "Upload your PAN card to complete KYC — Today" surface here)
  - **Agronomist Advisory**: teal bot box from `dashboard/home.intelligence` (`GET /v1/intelligence` fallback); "No advisory available right now." when empty (currently is)
  - Data flow: one-shot `GET /v1/dashboard/home` (weather, tasks, mandiRates, intelligence, notifications) with the web's fallbacks; coins from `GET /v1/gamification/status`
- [x] **My Diary** (ecosystem sidebar label; cockpit quick action: **Farm Diary**) (routed from cockpit quick action, web `/farmer/diary`) — `FarmDiaryPage` (route `/#/farm-diary`)
  - P&L cards (Total Crop Income / Total Farm Expenses / Net Farm Profit) from `GET /v1/diary/analytics/summary`; entries list from `GET /v1/diary/entries`
  - Add Diary Entry dialog (8 entry types, per-type categories, crop/party/tradeType for trades, amount, date, notes) → `POST /v1/diary/entries` (server awards ~15 AgriCoins per entry); delete → `DELETE /v1/diary/entries/{entry_id}`
- [x] **My Crops / माझी पिके** — `MyCropsPage` (tabs: My Crops / NPK Calculator) — `GET /v1/farmer/crops`, `PATCH /v1/farmer/crops/{cycle_id}`
  - **Fertiliser Recommendation (NPK)** (web parity: `/farmer/crops` → NPK Calculator tab): form with N/P/K kg-per-hectare inputs (defaults 40/20/10), crop dropdown (Wheat/Onion/Soybean/Tomato/Cotton), soil dropdown (Black/Red/Alluvial/Clay) → `POST /v1/advisory/npk` → result card with Urea/DAP/MOP kg-per-acre dosage tiles + server recommendation lines
- [x] **AI Crop Plan / पीक नियोजन** — `AiCropPlanPage` (tabs: Plan My Season / My AI Plans) — web `/farmer/crop-plan` (`AiCropPlanView`)
  - **Plan My Season** (web parity form): Soil Type (Black regur / Red laterite / Alluvial / Clay), Irrigation (Drip / Sprinkler / Flood-canal / Rainfed), Plot Size (acres, default 2), District (default Nashik), Season (Auto-detect / Kharif / Rabi / Zaid — calendar auto-detect: Jun–Oct Kharif, Mar–May Zaid, else Rabi), Crop History chips → `POST /v1/advisory/crop-plan` → 2–3 option cards (crop, variety, rationale, est. profit, tiles for sowing window / duration / water need / expected yield / est. cost / market outlook, key risks, task checklist) + Profit/Revenue/Cost comparison bars + rotating progress messages while Gemini generates
  - **Confirm Plan** → `POST /v1/advisory/crop-plan/confirm` (`{crop, district, season, rationale, planDetails}`) → creates a real crop cycle + scheduled tasks (`{cropCycleId, created, taskIds}`); card flips to "Plan Confirmed" with a "Planned" badge (also for crops already in cycles) — "nothing is saved until you confirm"
  - **My AI Plans** (web parity): `GET /v1/farmer/crops` filtered `fromPlanner == true`, newest first — crop, season, planned date, variety, stage chip, Duration/Yield/Est. Profit tiles, expandable plan details (sowing window, water, est. cost, revenue, rationale), "Update stage in My Crops" cross-link. Stats row: My AI Plans count, auto-detected season, total planned profit (Σ `planDetails.expectedProfitPaisa`, indicative)
  - Notes: the Gemini upstream can take 60–90 s live (app timeout 150 s; repeats are server-cached — `cached: true`); the model may return `expectedProfitPaisa`/`estimatedRevenuePaisa` = 0 (rendered as-is, same as the web). The old static 4-phase mock (`getAiCropPlanData`) was removed; `POST /v1/advisory/sowing-intent` is not used by this page.
- [x] **AI Doctor** — `AiCropDoctorPage` (app page title currently "AI Crop Doctor" — sidebar label is canonical; "AI Crop Doctor" is the web's in-page heading / cockpit quick action) — `POST /v1/advisory/disease-scan`, `GET /v1/advisory/disease-scans`, `GET /v1/advisory/pest-radar` (NPK moved to My Crops → NPK Calculator, matching the web)
- [x] **Rent Machinery** — `RentMachineryPage` (tabs: Find Equipment / My Requests) — web `/farmer/equipment`
  - Browse/book: `GET /v1/equipment`, `GET /v1/equipment/{equipment_id}/slots`, `POST /v1/equipment/{equipment_id}/quote`, `POST /v1/equipment/slots/{slot_id}/book`, `POST /v1/equipment/slots/{slot_id}/waitlist`
  - My side: `GET /v1/equipment/my-bookings`, `POST /v1/equipment/bookings/{booking_id}/cancel`
  - **Post Equipment Request** (web parity): `POST /v1/equipment/demand-posts`, `GET /v1/equipment/demand-posts/mine`, `DELETE /v1/equipment/demand-posts/{post_id}` — farmer posts a machine need, owners quote
  - Notes: type filter chips + search map to the `type`/`q` query params; slot picker → quote (hourly) → book; waitlist when no open slot. Empty server board falls back to sample machines (marked with a banner); demo bookings are kept locally like `_localCreatedLots`.
- [x] **My Produce / माझे उत्पादन** — `MyProducePage` (app tile currently "My Products") — `POST/GET /v1/market/lots`, `GET /v1/market/lots/{lot_id}`, `PUT /v1/market/lots/{lot_id}`, `POST /v1/market/lots/{lot_id}/submit-for-review`, `POST /v1/market/lots/{lot_id}/mark-sold`, `POST /v1/market/lots/{lot_id}/relist`, `GET /v1/market/lots/{lot_id}/offers`, `POST /v1/offers/{offer_id}/accept`, `POST /v1/offers/{offer_id}/reject`
- [x] **Vyapari Requirements / व्यापारी मागण्या** — `VyapariRequirementsPage` (tabs: Demands / Matches / Applications / My Deals + All-vs-Industrial audience filter) — web `/farmer/demands` (app tile currently singular "Vyapari Requirement")
  - Browse demands: `GET /v1/demands/browse` (public live feed of buyer posts — the farmer-facing board), `GET /v1/demands/matches` ("matches your crops"). Note: `GET /v1/broker/buyer-requirements` is broker-role only (verified `FORBIDDEN_ROLE` for farmer tokens) — farmers use `/v1/demands/*`.
  - **Apply to a demand** (web parity): `POST /v1/leads` (price, quantity, supply basis one-time/recurring, location, message, optional MPIN; server enforces KYC) — applications listed from `GET /v1/leads/mine` (`sent`), industrial applications = audience filter.
  - Respond via deals: `GET /v1/farmer/deals`, `POST /v1/farmer/deals/{deal_id}/accept`, `POST /v1/farmer/deals/{deal_id}/respond`, `GET/POST /v1/farmer/deals/{deal_id}/messages` (in-page chat bubbles). Demand cards also cross-link to My Produce ("List Lot").
- [x] **Rent Land** — `RentLandPage` (tabs: Browse Land / My Needs / My Leases) — web `/farmer/land`
  - Browse: `GET /v1/land/listings` (public farmland discovery — farmer-facing; `GET /v1/land/requirements/browse` is the landlord board, `FORBIDDEN_ROLE` for farmers)
  - Needs: `POST /v1/land/requirements`, `GET /v1/land/requirements/mine` — **KYC-gated server-side** (`KYC_REQUIRED`); the page surfaces the KYC message instead of posting
  - Lease flow: `POST /v1/land/lease-requests`, `GET /v1/land/lease-requests/mine`, `GET /v1/land/leases`, `POST /v1/land/leases/{lease_id}/payments` (Pay Rent dialog)
- [x] **My Connections / माझे संपर्क** — `MyConnectionsPage` — web `/farmer/connections`
  - Trade partners derived from `GET /v1/farmer/deals`, **Sent Applications / Received Enquiries** from `GET /v1/leads/mine` (web `MyConnectionsView` parity), following list from `GET /v1/users/me/follows`, chat rooms via `POST /v1/broker/deals/{deal_id}/chat-room`
- [x] **Mandi Prices / बाजारभाव** — `MandiPricesPage` (tabs: Prices / My Alerts) — `GET /v1/mandi/live`, `GET /v1/mandi/live/filters`, `POST /v1/mandi/live/refresh`, `GET /v1/mandi/prices`, `GET /v1/mandi/prices/history`, `GET /v1/mandi/compare`, `GET /v1/mandi/forecast`, `GET/POST /v1/mandi/watchlist` (My Alerts tab = watchlist, web parity)
- [x] **Book Vehicle** — `BookVehiclePage` (tabs: Book Vehicle / My Bookings with status chips All · Ongoing · Upcoming · Previous · Cancelled) + `TransportBookingDetailPage` (tracking stepper, POD OTP, confirm-delivery, cancel) — web `/farmer/transport` + `/farmer/transport/:id`
  - `POST /v1/transport/fare-estimate`, `POST/GET /v1/transport/bookings`, `GET/PATCH /v1/transport/bookings/{booking_id}`, `GET /v1/transport/bookings/{booking_id}/pod-otp`, `POST /v1/transport/bookings/{booking_id}/confirm-delivery`, `POST /v1/transport/bookings/{booking_id}/cancel`
  - Notes: server fare table is currently unseeded (every `vehicleType` → `UNKNOWN_VEHICLE_TYPE`, `fare-trends` sampleSize 0), so the page falls back to an indicative local estimate (base + per-km per vehicle type, labelled as indicative) and keeps the booking locally as "Pending Confirmation" when the POST is rejected. POD OTP + confirm-delivery wired for server bookings.

### Routed extras (web `/farmer/*` outside the sidebar — implemented per `mainfeatures.md` §3.1)

- [x] **Agri Export desk** — `AgriExportPage` (tabs: Opportunities / Applications / Connections / Readiness) — `GET /v1/exporter/opportunities`, `POST /v1/exporter/rfqs/{rfq_id}/applications`, `GET /v1/exporter/applications/mine`, `GET /v1/exporter/connections/mine`, `GET/PUT /v1/exporter/readiness/mine`
- [x] **Post to Buyers** — `PostToBuyersPage` (direct produce posts) — reuses `POST/GET /v1/market/lots`
- [x] **Coins** — `CoinsPage` (wallet, tier progress, streak, rewards, ledger) — `GET /v1/gamification/status`, `GET /v1/gamification/ledger`, `GET /v1/gamification/rewards`

---

## App Design & Theme

Reference image: `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png`. Shared tokens: `docs/12_app_design_theme.md`.

- **Header:** emerald gradient (`#2E7D32 → #388E3C → #43A047`, bottom radius 28) with brand leaf + `Agrovercity`, `● Live Data` pulse badge (`#00E676`), circular farmer avatar, notification bell with red badge, `EN / HI / MR` switcher.
- **Search:** full-width white pill — placeholder "Search farming services, crops, pests..." with mic icon.
- **Promo carousel:** auto-advancing `PageView` banners (crop advisory orange-yellow, seeds discount, live mandi ticker) with active-pill page dots.
- **All Services 3×2 pastel grid:** rounded 18 px cards, circular icon + label — Crop Health (mint), Market Prices (peach), Weather Advisory (sky), Soil Testing (sand), Agri Loans (gold), Government Schemes (rose).
- **Bottom nav (sculpted):** `Switch Persona` (left) | floating circular green **AI Bot** FAB with sparkles (center notch) | `All Tools` (right).
- **Module tiles** follow the same pastel-card language: Rent Machinery (sky / tractor), Vyapari Requirements (peach), Rent Land (mint / teal), My Connections (lavender), Book Vehicle (blue), Mandi Prices (gold `#FFF8E1` with green/red rate deltas); a second tile row carries the web routed extras — Agri Export (sky), Post to Buyers (peach), Kisan Coins (gold).
- **Feature pages** share one scaffold (`FarmerPageScaffold` in `lib/screens/farmer/farmer_page_common.dart`): emerald-gradient app bar (`#2E7D32 → #388E3C → #43A047`, bottom radius 24) with back button, icon + title/subtitle, **refresh button** (`FarmerRefreshButton` — spins while the page's load future re-runs, tooltip Refresh / रिफ्रेश / रीफ्रेश, wired to every page's existing fetch method via `onRefresh`), `● Live` badge, pill tab bars, pastel-bordered cards, status chips, EN/HI/MR strings — same language as the landing header.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.1)

The web **Farmer Menu** is the canonical options list — the mobile farmer landing grid mirrors it 1:1, and each tile opens a dedicated page with the web page's tabs/options:

| Web option (canonical label — `docs/13`) | Web route | Mobile tile → page |
| :--- | :--- | :--- |
| **Dashboard** (farmer cockpit) | `/farmer` | Farmer Cockpit → `FarmerCockpitPage` (+ `FarmDiaryPage` via quick action, `/farmer/diary`) |
| **My Crops / माझी पिके** — crop records | `/farmer/crops` | My Crops → `MyCropsPage` |
| **AI Crop Plan / पीक नियोजन** | `/farmer/crop-plan` | AI Crop Plan → `AiCropPlanPage` (Plan My Season / My AI Plans tabs) |
| **AI Doctor** | `/farmer/crop-doctor` | AI Crop Doctor → `AiCropDoctorPage` (tile to be renamed "AI Doctor" per `docs/13`) |
| **Rent Machinery** — rental browse/booking (+ Post Equipment Request) | `/farmer/equipment` | Rent Machinery → `RentMachineryPage` |
| **My Produce / माझे उत्पादन** — produce lots | `/farmer/lots` | My Products → `MyProducePage` (tile to be renamed "My Produce" per `docs/13`) |
| **Vyapari Requirements / व्यापारी मागण्या** — buyer demands board (incl. industrial applications) | `/farmer/demands` | Vyapari Requirement → `VyapariRequirementsPage` (tile to be renamed "Vyapari Requirements" per `docs/13`) |
| **Rent Land** — farmland leasing browse | `/farmer/land` | Rent Land → `RentLandPage` |
| **My Connections / माझे संपर्क** — trade connections | `/farmer/connections` | My Connections → `MyConnectionsPage` |
| **Mandi Prices / बाजारभाव** (+ My Alerts watchlist) | `/farmer/mandi` | Mandi Prices → `MandiPricesPage` |
| **Book Vehicle** — transport booking + detail/tracking | `/farmer/transport`, `/farmer/transport/:id` | Book Vehicle → `BookVehiclePage` + `TransportBookingDetailPage` |

**Routed extras (implemented in-app as landing tiles, row 5):** Agri Export desk (`AgriExportPage` — opportunities / applications / connections / readiness tabs, `/farmer/export/*`); Post to Buyers (`PostToBuyersPage`, `/farmer/post-to-buyers`); Coins (`CoinsPage`, `/farmer/coins`).

The farmer also sees the shared Ecosystem Hubs (§2.3, see `docs/01`). Theme per `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png` — emerald gradient header, pastel 3×2 grid, AI Bot FAB.
