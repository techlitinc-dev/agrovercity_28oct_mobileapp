# 07. Agri Vyapari Module (persona key: `seller` — canonical web ID for Agri Vyapari per `mainfeatures.md` §1; the app roster's `vyapari` key currently maps to the removed v2 `broker` persona, see `gapmodule0.md`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Vyapari console (`/vyapari*` — Dashboard, Find Produce, Post Requirement, My Connections, Mandi Prices) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.4. (Profile & Verification was on the old web menu; the current "Vyapari Trade" menu has 5 items — it was removed from the app 2026-12-10, page + dev route + seller-profile API went with it.)

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: **`VyapariLandingScreen`** (`lib/screens/vyapari/vyapari_landing_screen.dart`) — the Farmer landing layout end-to-end (emerald header + search, banner carousel with the live-mandi banner, All Services grid of the 6 canonical tiles, live "My Vyapari Desk" context card from `GET /v1/broker/dashboard` + `GET /v1/broker/trust-tier`, bottom nav Switch Persona · AI Bot · All Tools), amber `#F57C00` accents. Routed from `HomeScreen` + ALL persona-switch callbacks (the `seller` branch was added to the farmer/WH/AMS/landlord/transporter landings' switchers). The stale 10-tile legacy `seller` menu in `persona_menu.dart` was removed — the canonical 6-tile menu (docs/13 §5 labels) now lives under the `seller` key (the `vyapari` roster key is the removed-v2 broker persona, `gapmodule0.md` §2).
> **2026-12-15 reliability pass:** the Post a Requirement form starts **empty** with per-field trilingual hints (crop/quantity required validate on Save), and the requirements list renders the shared `LoadErrorState` (message + Retry) on load failure instead of a silent empty screen — `ApiService.lastLoadError('vyapari.demands')`, 8 s `listTimeout` (pattern in docs/02 intro).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §5 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `VyapariDashboardPage` (web `/seller` SellerHome parity, rebuilt 2026-12-14): **New Applications** + **Active Requirements** stat cards (→ Post Requirement) and the **Recent Connections** list (latest 5 leads, farmer · crop · status, View All → My Connections; empty state) — `GET /v1/demands?status=all` (active = status `open`) + `GET /v1/leads/mine?filter=sent` (new applications = `source=demand` & `status=submitted`) (V4b, 12x). The broker widgets from the old dashboard (deals/leads/evidence tiles, commission card, trust card, network counts, offers-awaiting, settlements) were **removed** with the web "Vyapari Trade" menu; the landing's live "My Vyapari Desk" context card still uses V1-V2.
- [x] **Find Produce** — `FindProducePage` + `LotDetailPage`: crop filter chips (**All, Soybean, Onion, Wheat, Cotton, Maize, Tomato, Turmeric, Chilli, Other**) + **District / state** filter → `GET /v1/market/lots/browse?crop=&state=` (V5, extended 2026-12-14); the **Other** chip fetches unfiltered and keeps only lots whose crop is outside the 8 named chips (client-side — the server has no not-in param; user's explicit ask, no web equivalent). Lot cards + lot detail with the offers list / Place Offer (`POST /v1/offers`) unchanged — V5-V9.
  - **Lot photos visible to buyers + price chip fix (2026-12-15):** Find Produce cards and the Lot Detail page now render the farmer's produce photo (`photos[0]` via `ApiService.absoluteMediaUrl`, fallback icon; detail page shows a large banner + a "+N more photo(s)" line when the lot has several) — previously nothing rendered images at all. The reserve-price chip/row also reads `expectedPricePerQuintal`/`expectedRate` (the server's actual fields — the old keys never matched, so the price never showed). Live-verified on the real board (photos load, qty/grade/reserve chips populate).
- [x] **Post Requirement** — `PostRequirementPage` (web `/seller/demands` SellerDemandsManager parity, rebuilt 2026-12-14): **My Requirements** list (Open/Closed sections from `GET /v1/demands?status=all`, variety/grade/max-price/location/needed-by chips, **Close Requirement** → `POST /v1/demands/{id}/close`) + the full **Post a Requirement** form — helper line, Crop*, Variety ("Any / optional" + crop varieties + Other), Quantity (q)*, Max Price (₹/q), Grade A/B/C, Delivery / Pickup Area*, Needed By (date picker), Quality Notes / Message, the "No advance, no escrow…" footer, submit → `POST /v1/demands` `{crop, variety, quantity, unit:"quintal", qualityGrade, maxPrice, deliveryLocation, neededBy, notes}` (V4b-V4d). The broker **Market Board** tab and the `GET|POST /v1/broker/buyer-requirements` + `respond` methods (old V11-V12) were **deleted** with the old web menu scope.
- [x] **My Connections** — `VyapariConnectionsPage` + `DealDetailPage`: leads add/edit/delete, deals with milestone timeline (add), payment-capture, release-payout, contract/receipt views, deal chat (`POST /v1/broker/deals/{id}/chat-room` → generic `ChatThreadPage`) — V13-V15 (reuses the farmer module's `openDealChatRoom`)
- [x] **Mandi Prices** — `VyapariMandiPricesPage`: vyapari rates board (reuses the farmer module's `getVyapariRates`, 12g), live mandi rows (reuse), crop compare (`GET /v1/mandi/compare?crop=` — 422 without crop) — V16-V17
- [x] ~~**Profile & Verification**~~ — **removed 2026-12-10**: dropped from the web "Vyapari Trade" menu (5 items now); the app page, the `/vyapari-profile` dev route and the `GET|PUT /v1/seller/profile` API methods (V18, its only consumer) were deleted with it
- Deal lifecycle (supporting): milestones GET|POST, payment-capture, release-payout, contract, receipt wired in the deal detail; `analytics/movers` is **501** server-side ("not available for the government data feed yet") — not built; disputes not in the web menu scope

---

## Implementation Notes (2026-12-08; persona dedup + Profile & Verification removal 2026-12-10; seller-surface rebuild 2026-12-14)

- **Dashboard / Find Produce / Post Requirement rebuilt to the web seller console (2026-12-14):** the three pages now mirror `SellerHome` / `SellerLotDiscoveryView` / `SellerDemandsManager` (`/seller*`). Dashboard = New Applications + Active Requirements + Recent Connections only (user: "remove the others all") — the web's quick-action cards and the KYC "Verify Now" banner were deliberately **not** ported (no Profile & Verification target since 2026-12-10); a KYC/role refusal from the API surfaces as the verbatim server message in the form. Find Produce gained the web chip row + District / state filter (server `crop`/`state` params; **Other** chip = client-side "not one of the 8 named crops", the user's ask — no web equivalent). Post Requirement switched from the broker board (`/v1/broker/buyer-requirements`, incl. the Market Board tab) to `/v1/demands` (list/create/close); **Edit** and the per-application **Contact Farmer** MPIN unlock sheet exist on the web but were **not** built (gapmodule0). Dead broker requirement methods (`getBuyerRequirements`, `postBuyerRequirement`, `respondToBuyerRequirement`) deleted; the broker V1-V4/V13-V17 family stays (landing context card + My Connections are still broker-backed).
- **Single Vyapari persona (2026-12-10):** the roster's duplicate `vyapari` option (titled "Agri Vyapari", server-dropped alias) was **removed** — `seller` titled **"Vyapari"** is the sole vyapari persona (gapmodule0 gap #2 closed by user decision; the web `PERSONA_LABELS` still says "Agri Vyapari", the app deliberately renders "Vyapari"). `findByKey` normalizes the server `broker` echo to `seller`; `appPersonaKey('broker') → 'seller'`; `serverProfileType` dropped the dead `vyapari` case; the free-text activation alias maps "vyapari" → `seller`.
- **API methods V1-V17** in `api_service.dart` (vyapari block after the transporter T-block; V18 removed with the page 2026-12-10, V11-V12 removed 2026-12-14; the demands trio is V4b-V4d next to the broker block). Reuse over duplication: `getVyapariRates` (farmer 12g), live-mandi family, `openDealChatRoom` (11-series), `getLeadsMine` (12x) — not re-created.
- **Live server truths (curl-verified on `65.20.92.22:8000`):** `/v1/broker/*` reads are 200 with the `broker`-role token and **403 FORBIDDEN_ROLE** with the `seller`/farmer quick-login personas → degrade to `[]`/`{}`; `GET /v1/demands?status=all` and `POST /v1/demands` are seller-reachable (swagger `DemandCreate` requires only `crop` + `quantity`; `qualityGrade` enum A/B/C); `GET /v1/market/lots/browse` accepts `crop`/`state`; `GET /v1/mandi/compare` → 422 without `crop`; `GET /v1/mandi/analytics/movers` → 501.
- **Naming collision resolved:** the farmer module already ships `MandiPricesPage`; the vyapari one is `VyapariMandiPricesPage` (main.dart routes `/mandi-prices` → farmer, `/vyapari-mandi` → vyapari).
- **Tests:** `test/vyapari_landing_test.dart` (6) + `test/vyapari_module_test.dart` (8 — dashboard 3-section render + broker-widget absence, chip row render, `?crop=` query + Other client filter, Place Offer body, requirements list, Close POST path, full form payload to `/v1/demands`) — MockClient per endpoint. **Live Playwright suite** `test_vyapari.py` (36 checks — dashboard sections + removed-widget absence, all 10 chips + district filter, form fields/helper/footer + empty-submit guard, connections tabs, mandi tabs; dev routes `/vyapari-*` render lang=mr).
- Full suite 249/249, `flutter analyze` clean (2026-12-14).

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Vyapari persona tile — amber `#F57C00` on `#FFF3E0`), `images_reference/menu/menu.png` (mandi gold `#FFF8E1` / `#FFA000`, ads lavender). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** amber accent for deals and commissions; mandi screens reuse the gold live-price language (Coins & Rewards / Mandi tiles); shared emerald brand header.
- **Find Produce:** horizontal crop chip row (All + 8 crops + Other, amber selected state) above a **District / state** field; lot cards keep the amber qty/grade/price chips and open the lot detail.
- **Post Requirement:** scrollable bottom-sheet form in the web field order with the helper line on top and the "No advance, no escrow…" footer note above the submit; requirements list shows Open/Closed sections with status chips.
- **Deals:** milestone timeline with green completed / amber pending dots; commission summary card; receipt rows with PDF download (list-row style from `userprofile/user_profile.png`).
- **Mandi Prices:** same live-price board as the farmer module — modal rate in green bold, min/max range pills, arrival volumes, commodity filter chips, government-verified banner.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.4)

The web **Agri Vyapari** menu defines the active options — mobile persona grid mirrors it:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/seller` | Dashboard |
| Find Produce — farmer lot discovery | `/seller/lots` | Find Produce |
| Post Requirement — demands manager | `/seller/demands` | Post Requirement |
| My Connections | `/seller/connections` | My Connections |
| Mandi Prices — rates board | `/seller/rates` | Mandi Prices (vyapari rates) |

(The old 6th row, Profile & Verification (`/seller/profile`), was dropped from the web "Vyapari Trade" menu and removed from the app 2026-12-10 — the `/seller/profile` route stays registered on the web like other unlinked extras, but it is not a menu entry on either side.)

The deal-lifecycle endpoints in the checklist above back these screens (reached in-flow, not separate menu entries).

Note: the web distinguishes **seller** (Vyapari, this module) from **agriMarketSeller** (shop retail, `docs/04`). The app persona key is `seller` for both link/activate/dashboard — the legacy `vyapari` roster entry was removed 2026-12-10 (the server still echoes `broker`; `ApiService.appPersonaKey` maps it back to `seller`, see `docs/00`).

Theme: amber accent (`#F57C00` / `#FFF3E0`) per the Vyapari persona tile in `images_reference/profile_switch/profile_switch.png`.
