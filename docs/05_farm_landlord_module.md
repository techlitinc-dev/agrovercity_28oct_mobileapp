# 05. Farm Landlord Module (persona key: `landlord`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Farm Landlord console (`/landlord*` — Dashboard, Post Land Request, Requirement Requests, My Connections) must be mirrored 1:1. (Land Verification was removed 2026-12-14 — on the web it is only a routed extra, not a sidebar menu item; the app removed the page, the persona-menu entry, the router mapping, the `/landlord-verification` dev route and the exclusively-used L11/L12 document-verify API methods with it.) — verbatim labels per `docs/13` §3, same dialogs and API calls. Scope = `mainfeatures.md` §3.2.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: the `landlord` persona tile opens **`LandlordLandingScreen`** (`lib/screens/landlord/landlord_landing_screen.dart`, 2026-12-07) — the persona home reuses the **Farmer landing layout end-to-end** (`farmer_landing_screen.dart`): shared emerald brand header (Live Data pill, language chip, avatar → profile, notifications, ProfileCompletionBadge, search pill), promo banner carousel + dots, **All Services** header + See-all sheet, service-card grid of the **4 canonical tiles** (`lib/models/persona_menu.dart`, docs/13 §3 verbatim — Live Hub / Listings / Inbox / Leads badges, teal `#00897B` accents; the 7/12 Land Verification tile was removed 2026-12-14 with the web menu), a **My Landlord Profile** context card (AgriCoins + live `GET /v1/land/summary` Acres owned / Active leases / Pending requests — degrades to zeros for non-landlord sessions), and the sculpted bottom nav — **Switch Persona** (farmer → FarmerLandingScreen, womenShg → WomanHubLandingScreen, agriMarketSeller → AmsLandingScreen, other personas → PersonaLandingScreen), floating **AI Bot** (assistant sheet), **All Tools** (ecosystem menu sheet). `HomeScreen` routes `landlord` here; all persona landings' switch callbacks route back. Dev routes: `/#/landlord-dashboard`, `/#/landlord-listings`, `/#/landlord-requests`, `/#/landlord-connections` (`/#/landlord-verification` removed 2026-12-14 with the page). Playwright suite `test_farm_landlord.py` (21 checks live — Land Verification section removed with the page; Add Land sheet fields asserted via a tall-viewport scroll strategy); widget suites `test/landlord_module_test.dart` (7 tests — incl. the Add Land sheet with the full web-parity `POST /v1/land/listings` payload assertion) and `test/landlord_landing_test.dart` (5 tests — farmer-layout rendering with live summary values, 4-tile card navigation, See-all sheet, All Tools menu, AI Bot sheet).
> **2026-12-15 reliability pass:** the Add Land form starts **empty**. ~~State = Maharashtra stays as the web-mandated default~~ — **superseded 2026-12-17:** State is now a required field the landlord types (hint "e.g. Maharashtra"); the create-mode hardcoded District=Nashik / Water Source=Borewell pre-fills were removed too. The listings list renders the shared `LoadErrorState` (message + Retry) on load failure instead of a silent empty screen — `ApiService.lastLoadError('landlord.listings')`, 8 s `listTimeout` (pattern in docs/02 intro).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §3 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `LandlordDashboardPage` (`/landlord` parity): land-summary tiles (Acres owned · Active leases · Rent due this month (paise÷100) · Pending requests · Expiring leases · Total listings) from `GET /v1/land/summary` + **Profit dashboard** card (Income/Expenses/Net ₹ + monthly rows) from `GET /v1/land/profit-dashboard` + rent-dues card when present. **Server truths:** `/v1/land/analytics` is premium-gated (**402**) and `/v1/land/rent/dues` returns **403** without tenancy data — both degrade gracefully (no crash, dues card only renders with data)
- [x] **Post Land Request** — `PostLandRequestPage` (`/landlord/listings` parity, **Add Land rebuild 2026-12-14**): my-listings cards (status chip + **Verified** badge + survey/gat no · acres · village · ₹/acre/yr · water/irrigation · available-from), debounced search, and the **Add Land** sheet (the old "New Listing" button is now **Add Land**) — **Village \*** · **District \*** · **Taluka** · **State \*** (empty by default since 2026-12-17 — the web's "Maharashtra" default was removed; hint "e.g. Maharashtra", validated before submit) · **Area (acres) \*** · **Water Type \*** (Irrigated / Rainfed → `irrigated`)** · **Expected Rent (₹) \*** · **Rent Unit \*** (Per acre / year = `perAcrePerYear` · Total / year = `totalPerYear`)** · **Available From \*** (date picker) · **Survey/Gat No. (private)** ("Never shown publicly") · **Water Source** · **Soil** · **Min/Max Duration (months)** · **Permitted Crops / Restrictions** · **Farm Land Photo (optional)** (2026-12-19: camera + gallery chooser via the shared `media_picker_sheet` helper — image_picker under the hood → `POST /v1/uploads` → `photos: [url]`) · **Notes**, submit **List Land** (edit mode "Save Changes") → `POST/PUT /v1/land/listings[/{id}]` (`LandListingIn` — server-required: village, district, areaAcres, expectedRentRupees). **Live price-suggestion helper** kept (`GET /v1/land/price-suggestion` — village required; suggested ₹/acre + band or the verbatim "not enough leased-listing data" note, prefills the rent field). Success notice: "Land listed — it is live once identity KYC and moderation rules pass." · KYC error verbatim: "Complete your identity verification (KYC) to list farmland." **Server truth:** create is **KYC-gated** (`403 KYC_REQUIRED` for pendingKyc accounts) and **role-gated** for non-landlord sessions (`403 FORBIDDEN_ROLE`) — errors render inline in the sheet. Web extras not ported (recorded gaps): "Fill from saved address" picker and the listings-section "Docs Not Submitted" badge
- [x] **Requirement Requests** — `RequirementRequestsPage` (`/landlord/requests` parity): tabs **Lease Requests (N)** (`GET /v1/land/lease-requests`) with per-request farmer/crop/duration/message/offered-rent lines and **Accept** (`POST …/accept`) / **Counter** dialog (`POST …/counter {counterRentRupees*, note?, durationMonths?}`) / **Reject** dialog (`POST …/reject {reason?}`); **Farmer Requirements (N)** (`GET /v1/land/requirements/browse`) with **Respond** dialog (`POST …/respond {message, termsAccepted}`)
- [x] **My Connections** — `LandlordConnectionsPage` (`/landlord/connections` parity): **Leads by status** chips (All + new/contacted/negotiating/converted/dropped with live counts from `byStatus`), lead cards (farmer · listing · phone · notes list), one-tap status moves (`POST …/leads/{id}/status`), **Add Note** (`POST …/leads/{id}/notes`), **Chat** — opens the generic `ChatThreadPage` via `POST /v1/land/leases/{leaseId}/chat-room` when the lead carries a lease, otherwise an inline "chat unlocks once a lease is active" notice

Supporting lease-lifecycle endpoints (esign / escrow / milestones / ledger / renew / terminate / settlements — docs/05 checklist) remain wiring references for a later phase (the five §3.2 surfaces are complete without them; the chat-room piece is already live via the generic chat thread).

---

## App Design & Theme

Reference images: `images_reference/menu/menu.png` (7/12 Land Records tile — teal `#00897B` on `#E0F2F1`), `images_reference/app_themeimg.jpg`. Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** teal accent (`#00897B` / `#E0F2F1`) for land listings, verification badges and lease actions; shared emerald brand header.
- **Listings:** white rounded cards — land photo, survey/gat number chip, acres, price per acre, availability pill (green = available, amber = leased), `Verified` teal badge after document verification.
- **Post land / requirement forms:** full-screen bottom-sheet style (web ModalSheet parity) — rounded outlined fields with pastel leading icons, the **Add Land** sheet with water-type/rent-unit dropdowns + available-from date picker + optional photo upload, emerald gradient submit (**List Land**).
- **Lease flow:** step indicator chips (`1. Request → 2. E-sign → 3. Escrow → 4. Active`) reused from the registration wizard; emerald gradient CTAs (`Send Request →`, `Fund Escrow →`).
- **Records & receipts:** rent-receipt rows with PDF download action (list-row style from `userprofile/user_profile.png`). (7/12 record cards moved with Land Verification's removal — the farmer-side Ecosystem Land Records page keeps them.)

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.2)

The web **Farm Landlord** menu defines the active options — mobile persona grid mirrors it:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/landlord` | Dashboard |
| Post Land Request — land listings management | `/landlord/listings` | Post Land Request |
| Requirement Requests — incoming tenant/farmer requests | `/landlord/requests` | Requirement Requests |
| My Connections — leasing connections | `/landlord/connections` | My Connections |

The lease-lifecycle endpoints in the checklist above back these five screens (listing detail `/landlord/listings/:id`, lease detail `/landlord/leases/:id` are reached from within them, not separate menu entries).

Theme: teal accent (`#00897B` / `#E0F2F1`) — matches the 7/12 Land Records tile in `images_reference/menu/menu.png`.
