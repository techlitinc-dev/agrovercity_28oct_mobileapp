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

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §5 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `VyapariDashboardPage`: pipeline tiles (active deals / new leads / evidence due), commission card (earned/pending/paid + completed/payout), trust-tier card (`proven`, case status, SLA), network counts, offers-awaiting list, settlements count — `GET /v1/broker/dashboard`, `trust-tier`, `commissions`, `settlements` (V1-V4)
- [x] **Find Produce** — `FindProducePage` + `LotDetailPage`: lot cards (crop/variety, qty, grade, reserve, top bid, escrow badge), offers list with withdraw, Place Offer (`POST /v1/offers {targetType:'lot', targetId, pricePerUnit, quantity, ...}`) — V5-V9
- [x] **Post Requirement** — `PostRequirementPage`: My Requirements (split by the server-side `buyerId` — the board GET returns every open post and has no mine flag) + Market Board with Respond; create form with the 422-verified required fields (commodity / quantityQuintals / targetRate) — V11-V12
- [x] **My Connections** — `VyapariConnectionsPage` + `DealDetailPage`: leads add/edit/delete, deals with milestone timeline (add), payment-capture, release-payout, contract/receipt views, deal chat (`POST /v1/broker/deals/{id}/chat-room` → generic `ChatThreadPage`) — V13-V15 (reuses the farmer module's `openDealChatRoom`)
- [x] **Mandi Prices** — `VyapariMandiPricesPage`: vyapari rates board (reuses the farmer module's `getVyapariRates`, 12g), live mandi rows (reuse), crop compare (`GET /v1/mandi/compare?crop=` — 422 without crop) — V16-V17
- [x] ~~**Profile & Verification**~~ — **removed 2026-12-10**: dropped from the web "Vyapari Trade" menu (5 items now); the app page, the `/vyapari-profile` dev route and the `GET|PUT /v1/seller/profile` API methods (V18, its only consumer) were deleted with it
- Deal lifecycle (supporting): milestones GET|POST, payment-capture, release-payout, contract, receipt wired in the deal detail; `analytics/movers` is **501** server-side ("not available for the government data feed yet") — not built; disputes not in the web menu scope

---

## Implementation Notes (2026-12-08; persona dedup + Profile & Verification removal 2026-12-10)

- **Single Vyapari persona (2026-12-10):** the roster's duplicate `vyapari` option (titled "Agri Vyapari", server-dropped alias) was **removed** — `seller` titled **"Vyapari"** is the sole vyapari persona (gapmodule0 gap #2 closed by user decision; the web `PERSONA_LABELS` still says "Agri Vyapari", the app deliberately renders "Vyapari"). `findByKey` normalizes the server `broker` echo to `seller`; `appPersonaKey('broker') → 'seller'`; `serverProfileType` dropped the dead `vyapari` case; the free-text activation alias maps "vyapari" → `seller`.
- **API methods V1-V17** in `api_service.dart` (vyapari block after the transporter T-block; V18 removed with the page). Reuse over duplication: `getVyapariRates` (farmer 12g), live-mandi family, `openDealChatRoom` (11-series) — not re-created.
- **Live server truths (curl-verified on `65.20.92.22:8000`):** `/v1/broker/dashboard|trust-tier|commissions|settlements|leads|deals` are 200 with the `broker`-role token and **403 FORBIDDEN_ROLE** with the `seller`/farmer quick-login personas → reads degrade to `[]`/`{}`; `POST /v1/broker/buyer-requirements` is OPEN (201 for any session; required fields 422-verified) while its GET is broker-gated (403) — the page reflects exactly this; `GET /v1/mandi/compare` → 422 without `crop`; `GET /v1/mandi/analytics/movers` → 501.
- **Naming collision resolved:** the farmer module already ships `MandiPricesPage`; the vyapari one is `VyapariMandiPricesPage` (main.dart routes `/mandi-prices` → farmer, `/vyapari-mandi` → vyapari).
- **Tests:** `test/vyapari_landing_test.dart` (6) + `test/vyapari_module_test.dart` (6) — MockClient per endpoint; the Place Offer POST body is asserted; the grid test asserts 5 surfaces and the absence of Profile & Verification; widget suites green. **Live Playwright suite** `test_vyapari.py` (19 checks — dashboard cards, find-produce board, requirement form guard (empty-submit → verbatim validation), connections tabs, mandi tabs; dev routes `/vyapari-*` render lang=mr).
- Full suite 179/179, `flutter analyze` clean.

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Vyapari persona tile — amber `#F57C00` on `#FFF3E0`), `images_reference/menu/menu.png` (mandi gold `#FFF8E1` / `#FFA000`, ads lavender). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** amber accent for deals and commissions; mandi screens reuse the gold live-price language (Coins & Rewards / Mandi tiles); shared emerald brand header.
- **Find Produce:** lot cards — crop image, quantity (qtl), grade chip, reserve price, highest bid in green bold, escrow badge, `Place Offer →` emerald gradient CTA.
- **Post Requirement:** registration-card style form — rounded fields, step chips (quantity → price → delivery window).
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
