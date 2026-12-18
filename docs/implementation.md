# Agrovercity Mobile App — Module-wise Implementation Plan

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`
Web app (feature parity reference): `http://65.20.92.22:5173/`

Feature scope source: `mainfeatures.md` (finalized 9 personas + common features, derived from the web frontend code). Web surfaces outside that scope (Nursery, Exporter, Direct Buyer, Gaushala, Cold Storage, Superadmin, Agri Broker) are not tracked here.

> **Parity policy (docs/11 §Scope & Parity Policy — mandatory):** every page/tab/option/flow of the website is in app scope for the `mainfeatures.md` §1–§3 features; §4 appendix surfaces are excluded; the farmer routed extras (Agri Export desk, Post to Buyers, Coins page) are excluded by product decision. The farmer module below is the reference implementation of this bar — build every other module the same way (verbatim labels per `docs/13`, same dialogs, same endpoints).

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

**Auth note:** all endpoints need `Authorization: Bearer <token>` from `POST /v1/auth/login` (persona + MPIN) or OTP flow. Persona activation: `POST /v1/users/me/profiles/{profile_type}/activate` with app persona keys (`farmer`, `seller`, `transporter`, `womenShg`, `equipmentOwner`, `instructor`, `landlord`, `milkVendor`, `vyapari`, `agriMarketSeller`). Server type aliases are translated in `ApiService.serverProfileType` / `appPersonaKey` (`vyapari→broker`, `milkVendor→dairyManager`, `womenShg→womenHub`; `farmLandlord`→`landlord` on the reverse map). Exact app keys always pass through `switchPersona` untouched — fuzzy alias matching is reserved for free-text input (fixed 2026-12-08, see `gapmodule0.md` §14 + `test/persona_switch_routing_test.dart`).

---

## App Design & Theme

All modules follow the shared Agrovercity design system documented in [`docs/12_app_design_theme.md`](12_app_design_theme.md), derived from the reference assets in `images_reference/`:

- **Brand:** emerald green identity (`#2E7D32 → #388E3C → #43A047` gradients), logo badge + `LEARN • GROW • FEED THE WORLD` tagline (`images_reference/logo_cropped.png`), animated splash with floating leaves (`images_reference/logo_splashscreen.mp4`).
- **Theme mood:** clean white rounded cards on a mint scaffold, pastel icon tiles, yellow promo banners (`images_reference/app_themeimg.jpg`).
- **Key reference screens:** farmer landing (`images_reference/farmer_personna/…png`), login (`images_reference/login/…jpg`), registration wizard (`images_reference/registration/1.jpg`–`5.jpg`), All Tools menu (`images_reference/menu/menu.png`), profile switcher (`images_reference/profile_switch/profile_switch.png`), user profile (`images_reference/userprofile/user_profile.png`).
- **Component language:** emerald gradient pill CTAs, bottom sheets with drag handle, step indicator chips, sculpted bottom nav with floating AI Bot FAB, persona accent colors per module.
- **Language:** trilingual EN / हिंदी / मराठी with an on-the-fly language switcher; Devanagari title + English subtitle pattern.

Module-wise detail lives in the split files: `docs/00_auth_registration_persona_management.md` … `docs/10_gurukul_instructor_module.md`, plus `docs/11_cross_cutting_and_build_order.md` — each with its own "App Design & Theme" and "Web App Parity" sections scoped to `mainfeatures.md`.

**Web app parity (`http://65.20.92.22:5173/`):** each persona module mirrors the web sidebar options for the **finalized 9 personas** (`mainfeatures.md` §1) — mapping tables in every module doc. The shared web "Ecosystem Hubs" section maps to the mobile All Tools menu (`docs/01`). Web design tokens (Tailwind `agri`/`harvest`/`earth` palettes, Inter + Noto Sans Devanagari) are documented in `docs/12_app_design_theme.md` and align with the `images_reference/` emerald theme.

---

## 0. Auth, Registration & Persona Management (foundation)

- [x] Phone check / login / MPIN — `POST /v1/auth/check`, `POST /v1/auth/login`, `POST /v1/auth/mpin/verify`
- [x] OTP — `POST /v1/auth/otp/send`, `POST /v1/auth/otp/verify`
- [x] Registration wizard — `POST /v1/auth/register`, `POST /v1/auth/registration/profile`, `POST /v1/auth/registration/complete` — **2026-12-07 fix:** completes via the OTP-verified flow (idempotent profile retry → `registration/complete` before `/v1/users/me/*` calls); Path A `/v1/auth/onboard` (*new numbers only*, 409 `ACCOUNT_EXISTS` otherwise) is only the lost-token fallback, its 409 → login guidance + Login tab; `isNewUser=false` routes to Login only for `registrationStatus == 'completed'` (mid-registration resumes — see `test/registration_onboard_conflict_test.dart`)
- [x] Token refresh / logout — `POST /v1/auth/refresh`, `POST /v1/auth/logout`
- [x] Profile list / switch / activate — `GET /v1/users/me/profiles`, `POST /v1/users/me/profiles/{profile_type}/activate`
- [ ] Link new profile — `POST /v1/users/me/profiles` (body: `profileType`)
- [ ] Persona setup during onboarding — `PUT /v1/users/me/persona-setup`
- [ ] Per-persona dashboard payload — `GET /v1/users/me/dashboard/{profile_type}`
- [ ] KYC — `GET /v1/kyc/me`, `GET /v1/kyc/status`, `POST /v1/kyc/sessions`, `POST /v1/kyc/sessions/{session_id}/aadhaar-otp`, `POST /v1/kyc/sessions/{session_id}/aadhaar-verify`, `POST /v1/kyc/cases/{case_id}/docs/{doc_id}/upload`

---

## 1. Ecosystem Hub (common features — all personas)

App entry: All Tools menu (`lib/models/menu_tool_item.dart` → `lib/widgets/agrovercity_menu_sheet.dart`) with **canonical ECOSYSTEM_ITEMS labels** (12 tiles renamed, "Advertiesment" typo fixed, Women Hub tile removed — it is a persona, not a hub). **2026-12-18 (user decision):** the 13 tiles are in the user-mandated order — AI Analysis → AI Crop Scanner → My Diary → Profit & Loss → Government Schemes → My Land Records (7/12) → Agriculture News & Audio → Ads & Promotions → Invite & Earn → Coins & Rewards → Courses → Agri Market → Climate & Water (**Tree Plantation removed from the app entirely** the same day — tile, page, `/tree-plantation` route, tree API clients) — and each card renders **only the label in the user's selected language** (en/hi/mr triples mirror the destination pages' own trLang titles; the old fixed Marathi+English cards are gone). The `/menu` page language toggle now actually drives the sheet (previously dead) and persists via `StorageService`. Every tile opens a **dedicated web-parity page** under `lib/screens/ecosystem/` via `ecosystem_router.dart`; Ratings & Reviews / Saved & Following / Invite & Earn are also repointed from the profile menu. Full per-hub detail in `docs/01_ecosystem_hub.md`; Playwright suites `test_ecosystem_batch_{a,b,c,d}.py`; widget suite `test/all_tools_menu_test.dart` (5) + live 11/11 (2026-12-18).

- [x] **Agri Market** — `AgriMarketPage` (web `/mall` is itself a "Coming Soon" placeholder — mirrored verbatim) + `MallOrdersPage` (cancel/invoice-PDF/reorder) + `MallWishlistPage` (Move to Cart/Remove) — `GET /v1/orders`, `POST /v1/orders/{id}/cancel|reorder`, `GET /v1/orders/{id}/invoice.pdf`, `GET /v1/wishlist`, `POST /v1/cart/items`, `DELETE /v1/wishlist/items/{id}`
- [x] **Courses** — `CoursesPage` (Course Catalog: search/category/Free-Paid/enroll/save + **My Learning as stacked blocks (2026-12-18)**: **My Courses** (grouped continue/free/paid/awaiting/completed + progress bars) then **Saved Courses**, per-course **Chat with Instructor** → generic `ChatThreadPage` — the app's first in-app chat UI; the My Questions sub-pill + Ask Question dialog were **removed** (user decision)) — `GET /v1/courses`, `POST /v1/courses/{id}/enroll`, `POST/DELETE /v1/courses/{id}/save`, `GET /v1/courses/my-learning`, `GET /v1/courses/mine`, `POST /v1/courses/{id}/chat`, `GET/POST /v1/chat/rooms/{id}/messages`, `POST /v1/chat/rooms/{id}/read` (the `GET /v1/courses/my-questions` + `POST /v1/courses/{id}/questions` clients E56c/E56d went with the removed My Questions feature)
- [x] **Agriculture News & Audio** — `AgriNewsPage` (6 tabs Agri News/Videos/Blogs/Live Channels/Expert Talks/Workshops; share, blog like/bookmark, Remind Me, Register Free, Enroll Free) — `GET /v1/{news|videos|blogs|channels|expert-talks|workshops|channels/schedule}`, `POST /v1/blogs/{id}/like|bookmark`, `POST /v1/expert-talks/{id}/register`, `POST /v1/workshops/{id}/enroll`, `POST /v1/channels/schedule/{id}/remind`
- [x] **Payment & Transactions** (profile screen)
  - [ ] Wire real data: `GET /v1/payments/transactions`, `POST /v1/payments/order`, `POST /v1/payments/razorpay/order`, `POST /v1/payments/razorpay/verify`, `GET /v1/payments/{payment_id}/receipt.pdf`, `POST /v1/payments/{payment_id}/refund-request`
- [x] **Ratings & Reviews** — `RatingsCenterPage` (Pending/Received/Given tabs, Rate-now modal, reply flow) — `GET /v1/ratings/pending|mine|given`, `POST /v1/ratings`, `POST /v1/ratings/{id}/reply`
- [x] **Saved & Following** — `SavedFollowingPage` (Saved Items/Followed People/Saved Searches/Alerts tabs) — `GET /v1/users/me/saved`, `DELETE /v1/users/me/saved/{kind}/{refId}`, `GET /v1/users/me/follows`, `DELETE /v1/users/{id}/follow`, `GET/DELETE /v1/saved-searches*`, `GET/DELETE /v1/customer/product-alerts*`
- [x] **AI Analysis** — `AiAnalysisPage` (overall tiles + priority suggestions) — `GET /v1/ai-analysis?persona=`
- [x] **Government Schemes** — `GovernmentSchemesPage` (matched cards + Apply Now + State & National Agri Portals) — `GET /v1/schemes`, `GET /v1/schemes/portals`, `POST /v1/schemes/{id}/apply`
- [x] **Climate** — `ClimatePage` (Optimal Spray Window + Micro-Climate advice) — `GET /v1/water/schedule`
- [x] **My Land Records (7/12)** — `LandRecordsPage` (Gat/District search, record tiles, 7/12 PDF, Import to Profile) — `GET /v1/land-records/search`, `GET /v1/land-records/{id}/pdf`, `POST /v1/land-records/{id}/import`
- [x] **My Diary** — `FarmDiaryPage` deep pass (Edit entry via `PUT /v1/diary/entries/{id}`, Attach photo via upload + `POST /v1/diary/entries/{id}/photos`; P&L tiles + 8 entry types already existed)
- [x] **AI Crop Scanner** — `AiCropScannerPage` (upload canvas, Plot ID, multipart scan, retake gate, action protocol, Previous Scans) — `POST /v1/advisory/disease-scan` (image+plotId), `GET /v1/advisory/disease-scans`; farmer AI Doctor desk stays separate
- [ ] ~~**Tree Plantation**~~ — **removed from the app 2026-12-18 (user decision)** — `TreePlantationPage`, the tile, the `/tree-plantation` route and the tree API clients (E25–E28 + legacy `getTreeHubData`) deleted; web `/community/trees` unchanged
- [x] **Invite & Earn** — `InviteEarnPage` (stat cards, invite-code banner + Copy, Send Direct Invite whatsapp/sms, Referred Farmers) — `GET /v1/referrals/summary`, `POST /v1/referrals/invite`
- [x] **Ads & Promotions** — `AdsPromotionsPage` (stats, My Campaigns with Pause/Resume/Delete + CTR, Launch New Campaign form) — `GET /v1/ads/mine`, `POST /v1/ads`, `PUT/DELETE /v1/ads/{id}`
- [x] **Profit & Loss** — `ProfitLossPage` (income/expense/net cards fed by diary analytics for farmer, Crop-wise Economics from diary `byCrop`, locally-computed Break-even Calculator — cost/yield/expected-price, persona-aware Add Expense: farmer crop picker → diary entry, transporter trip picker → booking expenses, women hub line picker → enterprise expenses, others "not available yet"; farmer Season Report = diary CSV download) — `GET /v1/pnl/summary`, `GET /v1/farmer/crops`, `GET /v1/diary/analytics/summary`, `POST /v1/diary/entries`, `GET /v1/diary/report.csv`, `GET /v1/transport/bookings`, `GET/POST /v1/transport/bookings/{id}/expenses`, `GET/POST /v1/women/home-enterprise*` (the orphaned `POST /v1/pnl/crops/{id}/expenses` + blank `/v1/pnl/report.pdf` are unused upstream — gapmodule0)
- [x] **Coins & Rewards** — `CoinsRewardsPage` (4 tabs Wallet & Ledger/Rewards Store/Invite & Earn/Leaderboard, Redeem) — `GET /v1/gamification/{status|ledger|rewards|leaderboard}`, `POST /v1/gamification/redeem`

## 2. Farmer Module (persona key: `farmer`)

App entry: `lib/screens/farmer_landing_screen.dart` — every tile pushes a dedicated page under `lib/screens/farmer/` (shared scaffold `farmer_page_common.dart`, whose app bar carries a refresh button wired to each page's `onRefresh` reload); bottom-sheet modals were replaced by pages in the Dec-2026 parity pass.

> **2026-12-15 reliability pass (all modules):** create forms start empty with trilingual hints + Save validation (no demo pre-fills); `ApiService` records list-load failures (`lastLoadError(tag)`, 8 s `listTimeout`) and persona list pages render the shared `LoadErrorState` (message + Retry) instead of a silent empty screen; `getMyCropsData` normalizes `planDetails` into top-level fields so entered crop details render on the card. See docs/02.

- [x] **Dashboard** (Farmer Cockpit) — `FarmerCockpitPage` — web `/farmer` (FarmerHome) parity: tappable **Persona Profile** identity card (→ `UserProfileScreen`), overview cards (Active Lots / Mandi Rates N-Commodities / Booked Transport / Coins & Rewards), quick actions (AI Crop Doctor, Post Crop Lot, Book a Vehicle, Rent Yantra, Farm Diary), Buyers Are Looking For Your Crops (top-3 `GET /v1/demands/matches`), Nearby Mandi Live Rates (top-3 + Full Analytics link), Today's Farm Action (N/M Done; `POST /v1/tasks/{id}/done|dismiss`; KYC-upload tasks surface here) — one-shot `GET /v1/dashboard/home` with `/v1/mandi/vyapari-rates`, `/v1/tasks/today` fallbacks + identity/telemetry from `GET /v1/users/me/dashboard/farmer`. *(2026-12-15: "Agronomist Advisory" card + "Refresh Cockpit Telemetry" button removed by product decision — the advisory-only `GET /v1/intelligence` client went with them; app-bar refresh icon remains.)*
- [x] **Farm Diary** (`FarmDiaryPage`, cockpit quick action, web `/farmer/diary`) — P&L cards from `GET /v1/diary/analytics/summary`, entries from `GET /v1/diary/entries`, Add Entry dialog (8 types, per-type categories, trade crop/party) → `POST /v1/diary/entries`, delete → `DELETE /v1/diary/entries/{id}`
- [x] **My Produce** — lot cards render `photos[0]` + full server fields (quantityQuintal(s), ₹/q rate, location pickup, variety · harvest); loader dedupes by lot id; create → server reload (no duplicate after refresh)
- [x] **My Crops** — `MyCropsPage` (tabs My Crops / NPK Calculator) — `GET /v1/farmer/crops`, `PATCH /v1/farmer/crops/{cycle_id}`
  - NPK Calculator (2026-12-15): crop dropdown = 5 web-standard crops + the farmer's own crops ("— My Crops —" group from live cycles) + "Other…" with a validated free-text Crop Name field; any name posts to `POST /v1/advisory/npk` (plain-string crop, server accepts anything)
  - Fertiliser Recommendation (NPK): N/P/K (kg/ha) + crop + soil form → `POST /v1/advisory/npk` → Urea/DAP/MOP kg-per-acre result card (web parity: `/farmer/crops` NPK Calculator tab)
- [x] **AI Crop Plan** — `AiCropPlanPage` (tabs Plan My Season / My AI Plans)
  - Plan My Season: soil + irrigation + plot size + district + season (calendar auto-detect) + crop-history chips → `POST /v1/advisory/crop-plan` → 2–3 option cards (variety, rationale, profit, sowing window / duration / water / yield / cost / market outlook, risks, task checklist) + Profit/Revenue/Cost comparison bars; confirm via `POST /v1/advisory/crop-plan/confirm` → real crop cycle + scheduled tasks
  - My AI Plans: `GET /v1/farmer/crops` where `fromPlanner == true` — stage chip, Duration/Yield/Est. Profit tiles, expandable plan details, "Update stage in My Crops" link; stats row (plan count, season, Σ planned profit). AI upstream 60–90 s live (timeout 150 s, repeats server-cached); old static mock removed
- [x] **AI Doctor** — `AiCropDoctorPage` — web `/farmer/crop-doctor` 3-step parity: scan-mode cards (Leaf Disease / Insect-Pest / Nutrient Deficiency / Weed / Full Checkup) → photo (camera/gallery, ≤ 5 MB) → crop (crops-suggest autocomplete + 8 quick chips + Others) → `POST /v1/advisory/disease-scan` (multipart, 90 s, per-mode progress) → result card (severity, confidence, Treatment Plan tabs All/Biological/Chemical/Organic, preventive care, safety, .txt download + WhatsApp share) + Recent Field Scans history — `GET /v1/advisory/disease-scans`, `DELETE /v1/advisory/disease-scans/{scan_id}`, `GET /v1/reference/crops-suggest`, `GET /v1/advisory/pest-radar`
- [x] **Rent Machinery** (`RentMachineryPage`, tabs Find Equipment / My Requests (N)) — web `EquipmentRentalView` parity: toolbar (search debounce, All types, Any operator option, District / area, mm/dd/yyyy date, sort Latest/Rate/Next available), machine cards (Verified Owner, location · by owner, ₹N/acre|/hr via `pricingUnit`, Operator row, Next Available "Ask owner", View Details + Request Equipment), request status chips (All · Pending · Accepted / Upcoming · Completed · Declined / Cancelled)
  - Browse/book: `GET /v1/equipment` (`type`/`q`/`district`/`operator`), `GET /v1/equipment/{equipment_id}/slots`, `POST /v1/equipment/{equipment_id}/quote`, `POST /v1/equipment/slots/{slot_id}/book`, `POST /v1/equipment/slots/{slot_id}/waitlist`
  - My side: `GET /v1/equipment/my-bookings`, `POST /v1/equipment/bookings/{booking_id}/cancel`
  - Post Equipment Request (web parity): `POST /v1/equipment/demand-posts`, `GET /v1/equipment/demand-posts/mine`, `DELETE /v1/equipment/demand-posts/{post_id}`
- [x] **My Produce / माझे उत्पादन** (web canonical label; app tile + page title aligned) — `MyProducePage` — web `ProduceLotsView` parity incl. the full **Post New Produce Lot** form (crop search via crops-suggest, variety, quantity, 4 quality grades, expected price, village/taluka, harvest date, pickup gate, produce photo upload → `LotRequest`; KYC-gated server-side with the web's KYC message) — `POST/GET /v1/market/lots` (the My Produce loader uses **GET /v1/market/lots = the farmer's own lots** and filters `withdrawn`; the buyer-discovery feed `GET /v1/market/lots/browse` is NOT used here — 2026-12-16 fix; **2026-12-18:** every successful load also seeds the on-device own-lots fallback cache — `StorageService.saveOwnLotsCache` with the `open` lots — that vyapari-side Find Produce merges from when the server refuses the farmer-role endpoint while the seller profile is active, gapmodule0 #28), `GET /v1/market/lots/{lot_id}`, `PUT /v1/market/lots/{lot_id}`, `POST /v1/market/lots/{lot_id}/submit-for-review`, `POST /v1/market/lots/{lot_id}/mark-sold`, `POST /v1/market/lots/{lot_id}/relist`, `POST /v1/market/lots/{lot_id}/submit-for-review` (owner-publish fallback only — called after create when the created lot did NOT come back `open`; never on an `open` lot — live-verified 2026-12-17 that this flips `open` → `pending_review`, UN-publishing it), `POST /v1/market/lots/{lot_id}/relist` (**the publish step** — owner-publish fallback after submit-for-review so a farmer-posted lot reaches `open`; also the manual **Publish** action on `pending_review` cards and the recovery action on `taken_down` cards; owner-only, no status guard server-side — gap #22; publish failures surface the verbatim server error in the toast instead of a silent "saved" — 2026-12-17; product decision 2026-12-16: no pending-review gate, admin monitors/edits/deletes afterwards), `GET /v1/market/lots/{lot_id}/offers`, `POST /v1/offers/{offer_id}/accept`, `POST /v1/offers/{offer_id}/reject`, `GET /v1/reference/crops-suggest`, `POST /v1/uploads`
- [x] **Vyapari Requirements / व्यापारी मागण्या** (`VyapariRequirementsPage`, tabs Matches your crops / All requirements / My Applications (N) — web `BuyerDemandsView` parity: filter toolbar Crop/District/supply basis/Min q/Max q/supply date → `GET /v1/demands/browse`; applications with Browse requirements + status chips All/Submitted/Contacted/Deal completed/Closed → `GET /v1/leads/mine?filter=received&source=demand`, withdraw via `PATCH /v1/leads/{id}`)
  - Browse demands: `GET /v1/demands/browse` + `GET /v1/demands/matches` (farmer-facing boards; `GET /v1/broker/buyer-requirements` is broker-role only), apply via `POST /v1/leads` — payload contract live-verified 2026-12-16: `supplyBasis` must be the enum `farmGate|buyerCollection|deliveryToBuyer` (the old `one_time`/`recurring` → 422 "request validation failed") and `availableDate` (yyyy-mm-dd) is required; the app sheet sends exactly that (enum dropdown + required date picker prefilled from `neededBy`, recurring toggle → `canRecur`) + `GET /v1/leads/mine`, respond via deals: `GET /v1/farmer/deals`, `POST /v1/farmer/deals/{deal_id}/accept`, `POST /v1/farmer/deals/{deal_id}/respond`, `GET/POST /v1/farmer/deals/{deal_id}/messages`
- [x] **Rent Land** (`RentLandPage`, tabs Find Farm Land / My Land Requests (N)) — web `/farmer/land` (`FarmlandView`) parity: KYC banner; filter toolbar → server query (district, acres, maxRent, irrigated, availableFrom, sort: latest/rentAsc/rentDesc/area/available); listing cards verbatim (Verified Landlord / Land Docs Verified, "N acres · village", "location · by landlord", ₹ /acre/year | /year total, Water, Available From "Ask landlord", "… · Lease duration flexible"); View Details sheet (disclaimer, full grid, 7-point inspection checklist + LAND_DIRECT_CONNECT_TERMS verbatim); Send Interest modal (duration/start date/crop/rent+unit/message/terms → KYC-gated); requests chips All/Pending/Contacted/Deal Completed/Declined / Withdrawn; Create Land Request modal → requirements cards with Landlord Responses + Close; Withdraw / Update Outcome (stillInContact/dealDone/didNotHappen/withdrawn + final terms) / Rate landlord (`bookingKind: land_lease`) / Report (6 categories). Old Browse Land / My Needs / My Leases tabs (Pay Rent) removed for parity — leases stay in the API layer for the landlord module.
  - `GET /v1/land/listings`, `POST /v1/land/lease-requests`, `GET /v1/land/lease-requests/mine`, `POST /v1/land/lease-requests/{request_id}/outcome`, `POST/GET /v1/land/requirements(/mine)`, `DELETE /v1/land/requirements/{requirement_id}`, `POST /v1/land/reports`, `POST /v1/ratings` (`/v1/land/requirements/browse` is landlord-only; `GET /v1/land/leases` + `POST .../payments` remain available for the landlord module)
- [x] **My Connections** (`MyConnectionsPage`) — web `/farmer/connections` (`MyConnectionsView`) parity: a connection IS a lead — merged received+sent list (deduped, newest first), web `otherParty` resolution (buyerContact/farmerContact via `farmerId == me`), status labels Submitted/In contact/Deal completed/Did not happen/Withdrawn/Rejected, Call/WhatsApp (`url_launcher` from `phoneDigits`/`whatsappDigits`), Chat (chatRoomId; in-app chat pending), Update Outcome dialog (contacted/dealDone+finalRate/dismissed), farmer-only **Farm Land / जमीन भाडे** section (lease requests + responded requirements, hidden when empty, shared `land_connection_dialogs.dart`), KYC banner. Old deals-based Trade Partners / Following sections removed.
  - `GET /v1/leads/mine?filter=received|sent`, `PATCH /v1/leads/{lead_id}` `{status, finalRate?}`, `GET /v1/land/lease-requests/mine`, `GET /v1/land/requirements/mine`, `POST /v1/land/lease-requests/{id}/outcome`, `POST /v1/ratings`, `POST /v1/land/reports`
- [x] **Mandi Prices** (`MandiPricesPage`, tabs Prices (N) / My Alerts (N)) — web `/farmer/mandi` parity: meta strip (Reported · District · Source · Records · Refresh), district + Apply, commodity search, All mandis/varieties/grades filters, sort (Highest/Lowest modal, A–Z), watchlist star toggle + per-row watch/alert actions, My Price Alerts CRUD — `GET /v1/mandi/live`, `GET /v1/mandi/live/filters`, `POST /v1/mandi/live/refresh`, `GET/POST/DELETE /v1/mandi/watchlist*`, `GET/POST/DELETE /v1/price-alerts*`, `GET /v1/mandi/prices`, `GET /v1/mandi/prices/history`, `GET /v1/mandi/compare`, `GET /v1/mandi/forecast`
- [x] **Book Vehicle** (`BookVehiclePage` + `TransportBookingDetailPage`) — web `/farmer/transport` (`TransportBookingView`) parity: 3 option cards (Post a Transport Requirement / Book for a Produce Lot → `MyProducePage(pickForTransport)` + per-lot Book Transport with `sourceLotId` prefill / Request a Specific Transporter → directory sheet + direct request with `transporterId`); demand modal verbatim (saved-address pickup, packaging options, rate-card vehicle picker + capacity line, date ≥ today, Urgent pin, notes, DIRECT_CONNECT_TERMS_TEXT; server enforces crop+qty); My Transport Trips (N) with counted chips (web status grouping) + share link (`POST …/share`) + cancel; My Posted Requirements (N) with Applications → accept-bid (terms+MPIN) → contact reveal, cancel-load (cancelled stay listed); My Load Templates (N) repeat/delete. Old fare-estimate form removed (`/v1/transport/fare-estimate` kept in the API layer).
  - `POST /v1/transport/loads`, `GET /v1/transport/loads/mine`, `POST /v1/transport/loads/{id}/accept-bid`, `POST /v1/transport/loads/{id}/cancel`, `GET /v1/transport/load-templates`, `POST /v1/transport/load-templates/{id}/repeat`, `DELETE /v1/transport/load-templates/{id}`, `GET /v1/transport/directory`, `GET /v1/transport/vehicles`, `GET /v1/addresses`, `POST/GET /v1/transport/bookings`, `POST /v1/transport/bookings/{booking_id}/cancel`, `POST /v1/transport/bookings/{booking_id}/share`, `GET /v1/transport/bookings/{booking_id}/pod-otp`, `POST /v1/transport/bookings/{booking_id}/confirm-delivery`
- [⛔] **Agri Export desk** — web-only routed extra (`/farmer/export/*`); removed from the app (no sidebar entry on the web) — endpoints remain documented: `GET /v1/exporter/opportunities`, `POST /v1/exporter/rfqs/{rfq_id}/applications`, `GET /v1/exporter/applications/mine`, `GET /v1/exporter/connections/mine`, `GET/PUT /v1/exporter/readiness/mine`
- [⛔] **Post to Buyers** — web-only routed extra (`/farmer/post-to-buyers`); removed from the app — reuses `POST/GET /v1/market/lots`
- [⛔] **Coins page** — web-only routed extra (`/farmer/coins`); removed from the app — the cockpit **Coins & Rewards** overview card stays as a display-only live balance from `GET /v1/gamification/status`

---

## 3. Woman Hub Module (persona key: `womenHub` — canonical; app roster key `womenShg`)

App entry: `womenShg` persona tile → **`WomanHubLandingScreen`** (2026-12-07 — the Farmer landing layout end-to-end: emerald header + search, banner carousel, All Services grid of the **4 canonical tiles** (docs/13 §8), My Woman Hub Profile context card on live `GET /v1/women/dashboard`, bottom nav Switch Persona · AI Bot · All Tools) → dedicated pages under `lib/screens/woman_hub/` (the persona grid routes via `woman_hub_router.dart`). Out-of-scope stubs (demand board, orders, store, chat…) removed per docs/03. Dev routes `/#/woman-hub`, `/#/wh-businesses`, `/#/wh-garden`, `/#/wh-enterprise`; Playwright suite `test_woman_hub.py` (live CRUD cycles, all `/v1/women/*` ungated — **46/46 on 2026-12-07** after harness hardening + the `_sendJson` fix below) + widget suites `test/woman_hub_test.dart` (8 tests) and `test/woman_hub_landing_test.dart` (5 tests). **2026-12-07 fix:** `_sendJson` (shared by Woman Hub + Agri Market Seller) now times out at 12 s and converts `TimeoutException` → `ApiException` — a slow server used to escape the pages' `on ApiException` catches as an unhandled JS error.

- [x] **Dashboard** — `WomanHubDashboardPage` (Indian calendar, 5 garden stage chips + recent crops, Total business / Enterprise profit cards, Customer khata 4 tiles, water/fertilizer reminders) — `GET /v1/women/dashboard`
- [x] **My Business & Management** — `MyBusinessesPage` + detail (search, pause/resume, edit/delete; form incl. photo upload; Products CRUD; Customers khata CRUD + search; per-customer sale/payment records feeding the khata totals) — `GET/POST/PUT/DELETE /v1/women/businesses*`, `POST .../pause|resume`, `.../products*`, `.../customers*`, `.../customers/{cid}/records*`
- [x] **Kitchen Garden Planner** — `GardenPlannerPage` (5-stage tracker with one-tap advance, crop CRUD, water/fertilizer reminders + mark-done, yield log, templates) — `GET/POST/PUT/DELETE /v1/women/garden-crops*`, `POST .../stage|yield|reminders|reminders/{rid}/done`, `GET /v1/women/garden-templates`
- [x] **Home Enterprise Income** — `EnterpriseIncomePage` (product lines, monthly entries "profit = revenue − cost", expenses with server-required `month`, From/To ledger, 6-month profit graph, CSV export) — `GET/POST /v1/women/home-enterprise*`, `GET .../ledger|graph|export`, `DELETE .../expenses/{id}`

## 4. Agri Market Seller Module (persona key: `agriMarketSeller` — now in the app roster)

App entry: `agriMarketSeller` persona tile → **`AmsLandingScreen`** (2026-12-07 — the Farmer landing layout end-to-end: emerald header + search, banner carousel, All Services grid of the **12 canonical surfaces** (docs/13 §9), My Seller Profile context card on live `GET /v1/agri-market-seller/dashboard`, bottom nav Switch Persona · AI Bot · All Tools; `HomeScreen` + all persona landings route here) → dedicated pages under `lib/screens/agri_market_seller/` (the persona grid routes via `ams_router.dart`). Dev routes `/#/ams-*`; Playwright suite `test_agri_market_seller.py` (live CRUD — **40/40 on 2026-12-07** twice, after adding content-marker waits — the title renders before data loads); widget suites `test/agri_market_seller_test.dart` (14 tests across all 12 surfaces) and `test/ams_landing_test.dart` (5 tests: farmer-layout rendering with live dashboard values, card navigation, See-all sheet, All Tools menu, AI Bot sheet). The dedicated `/v1/agri-market-seller/*` family is used (per the web app), plus `POST/DELETE /v1/my-products` for the product create/delete (web ProductsView parity). **2026-12-07 verification:** live sweep — all 15 GETs 200 with the page-parsed shapes (`stock` = `{items, lowStockAlerts}`, `earnings` = `{salesRevenuePaisa, commissionPct, netPayoutPaisa, payoutHistory}`, `reports/sales`, `insights`, dashboard `productStats/adPerformance/alerts/ordersByStatus`).

- [x] **Dashboard** — `AmsDashboardPage` (revenue/orders/products, Alerts low/out-of-stock, Ad performance, Orders by status) — `GET /v1/agri-market-seller/dashboard`
- [x] **Shop Profile** — `AmsShopProfilePage` (form with IFSC validation + documents; Added seller profiles directory with "Your shop") — `GET/PUT …/shop`, `GET …/shops`
- [x] **My Products** — `AmsProductsPage` (New product form with price≤MRP validation; stock chips; delete) — `POST/DELETE /v1/my-products[/{id}]`, `GET …/products`
- [x] **Stock Management** — `AmsStockPage` (in/out/adjust entries + reason, low-stock alerts, movements) — `GET …/stock`, `POST …/stock/entries`, `GET …/stock/movements`
- [x] **Orders Received** — `AmsOrdersPage` (status buckets, Accept/Reject/Pack/Ship actions, dispatch form) — `GET …/orders`, `POST …/orders/{id}/action`, `PUT …/orders/{id}/dispatch`
- [x] **Enquiry Management** — `AmsEnquiriesPage` (search + date filters, respond, convert) — `GET …/enquiries`, `POST …/enquiries/{id}/respond|convert`
- [x] **Quotation Management** — `AmsQuotationsPage` (New quotation form, search + dates, price math) — `GET/POST …/quotations`
- [x] **Offers & Discounts** — `AmsCouponsPage` (coupon create + per-product offer pricing) — `GET/POST …/coupons`, `PUT …/products/{id}/pricing`
- [x] **Earnings** — `AmsEarningsPage` (revenue/commission/net payout + history) — `GET …/earnings`
- [x] **Reviews** — `AmsReviewsPage` (respond with moderation note) — `GET …/reviews`, `POST …/reviews/{id}/respond`
- [x] **Reports** — `AmsReportsPage` (revenue/discounts/cancellations/returns, top products, status breakdown, monthly) — `GET …/reports/sales`
- [x] **Insights** — `AmsInsightsPage` (demand forecast unlock note, pricing suggestions, sales insights) — `GET …/insights`

## 5. Farm Landlord Module (persona key: `landlord`)

App entry: `landlord` persona tile → **`LandlordLandingScreen`** (2026-12-07 — the Farmer landing layout end-to-end: emerald header + search, banner carousel, All Services grid of the **5 canonical surfaces** (docs/13 §3), My Landlord Profile context card on live `GET /v1/land/summary`, bottom nav Switch Persona · AI Bot · All Tools; `HomeScreen` + all persona landings route here) → dedicated pages under `lib/screens/landlord/` (the persona grid routes via `landlord_router.dart`). Dev routes `/#/landlord-dashboard|listings|verification|requests|connections`. Playwright suite `test_farm_landlord.py` (**22/22 on 2026-12-07**, twice) + widget suites `test/landlord_module_test.dart` (8 tests) and `test/landlord_landing_test.dart` (5 tests). Full per-page detail + server truths (402 analytics / 403 dues / KYC-gated create / FORBIDDEN_ROLE / inline dialog errors — toasts fired behind an open dialog are invisible) in [`docs/05`](05_farm_landlord_module.md). Live sweep: summary, profit-dashboard, listings/mine, lease-requests, requirements/browse, leads (+byStatus), settlements, plots 200 with page-parsed shapes; price-suggestion requires `village`; 7/12 search returns real records.

- [x] **Dashboard** — `LandlordDashboardPage` (summary tiles + profit card + dues) — `GET /v1/land/summary`, `GET /v1/land/profit-dashboard`, `GET /v1/land/rent/dues` (403-degraded), `GET /v1/land/analytics` (402-degraded)
- [x] **Post Land Request** — `PostLandRequestPage` (listings cards + search + create/edit form + live price-suggestion + delete) — `GET/POST/PUT/DELETE /v1/land/listings*`, `GET /v1/land/price-suggestion`
- [x] **Land Verification** — `LandVerificationPage` (listing picker → 7/12 search + import → submit documents → approve/reject) — `GET /v1/land-records/search`, `POST …/{id}/import`, `POST …/listings/{id}/documents`, `POST …/listings/{id}/verify-documents`
- [x] **Requirement Requests** — `RequirementRequestsPage` (lease requests Accept/Counter/Reject + requirements Respond) — `GET /v1/land/lease-requests`, `POST …/{id}/accept|reject|counter`, `GET /v1/land/requirements/browse`, `POST …/requirements/{id}/respond`
- [x] **My Connections** — `LandlordConnectionsPage` (leads by status + status moves + notes + lease chat via generic ChatThreadPage) — `GET /v1/land/leads`, `POST …/leads/{id}/status`, `POST …/leads/{id}/notes`, `POST …/leases/{id}/chat-room`
- Lease lifecycle (supporting, later phase): `GET/POST /v1/land/leases`, `POST .../esign`, `POST .../escrow/fund`, `GET/POST .../milestones`, `POST .../milestones/{index}/release`, `POST .../renew`, `POST .../terminate`, `GET .../ledger`, `POST .../disputes`, `GET /v1/land/settlements`, `GET /v1/land/rent-payments/{payment_id}/receipt`

---

## 6. Transporter Module (persona key: `transporter`)

App entry: **`TransporterLandingScreen`** (`lib/screens/transporter/`) — farmer landing layout, blue `#0288D1` accents. Phases 1+2 (2026-12-08): all 4 surfaces live.

- [x] **Dashboard** — cockpit 4 tabs (`TransporterDashboardPage` + `TransporterTripDetailPage` trip detail): Load Board (`GET /v1/transport/loads[?status=]`, `/matched`, `/my-bids`; `POST .../bid`, `.../bids/{bidId}/withdraw`), Live Trips (`GET /v1/transport/bookings` 11c + status timeline), Bilty (`GET .../bilty` + `.../receipt`), Trip P&L (`GET|POST .../expenses`, `GET /v1/transport/ledger/mine`); POD OTP `GET .../pod-otp` (11e) + `POST .../verify-pod-otp` + `.../confirm-delivery` (11f); `GET|PUT /v1/transport/profile`
- [x] **Vehicles and Drivers** — `TransporterVehiclesPage`: `GET /v1/transport/vehicles/my`, `POST/PUT/DELETE /v1/transport/vehicles[/{id}]`, `PUT .../availability {availableDates[]}`, `POST .../location`, `GET|POST /v1/transport/drivers`
- [x] **Booking Requests** — `TransporterBookingRequestsPage` (inbox buckets, Accept/Reject-with-reason, farmer chat, trip deep-link) — 11c + `T8-T11`
- [x] **My Connections** — `TransporterConnectionsPage` (booking counterparties + chat rooms with unread badges) — `GET /v1/chat/rooms`, `POST /v1/chat/direct {bookingId}` → `ChatThreadPage` (`T18`)
- Supporting (loads/bidding): `POST /v1/transport/loads/{load_id}/accept-bid` is the **farmer-side** MPIN-gated accept (11m, reused by docs/02); `POST /v1/transport/fare-estimate` (11a) — booking creation is farmer-side, no transporter UI
- Tests: `test/transporter_landing_test.dart` (7) + `test/transporter_module_test.dart` (7) + `test/transporter_phase2_test.dart` (5) + Playwright `test_transporter.py` (23 checks ×2)

---

## 7. Agri Vyapari Module (persona key: `seller` — canonical per `mainfeatures.md` §1; app `vyapari` key = removed-v2 broker, see `gapmodule0.md` §2)

App entry: **`VyapariLandingScreen`** (`lib/screens/vyapari/`) — farmer landing layout, amber `#F57C00`; routed from `HomeScreen` + all persona-switch callbacks. All 6 §3.4 surfaces live (2026-12-08).

- [x] **Dashboard** — `VyapariDashboardPage`: pipeline/commission/trust-tier/network/offers-awaiting (`GET /v1/broker/dashboard`, `trust-tier`, `commissions`, `settlements` — V1-V4)
- [x] **Find Produce** — `FindProducePage` + `LotDetailPage`: lots browse, offers, place/withdraw (`/v1/market/lots/*`, `/v1/offers*` — V5-V9). **2026-12-18 (gapmodule0 #28):** the caller's own `open` lots are merged into the feed with a **Yours** badge — live from `GET /v1/market/lots` when reachable; when the seller/vyapari profile is active that endpoint returns 403 FORBIDDEN_ROLE, so the merge falls back to the on-device own-lots cache (`StorageService`, seeded by My Produce / a previous successful merge, cleared on logout). E2E-verified with the real UI persona switch.
- [x] **Post Requirement** — `PostRequirementPage`: mine (by buyerId) + board + respond (`/v1/broker/buyer-requirements` — V11-V12)
- [x] **My Connections** — `VyapariConnectionsPage` + `DealDetailPage`: leads CRUD, deals + milestones + payment-capture/release-payout + contract/receipt + chat (V13-V15; reuses `openDealChatRoom`)
- [x] **Mandi Prices** — `VyapariMandiPricesPage`: vyapari rates (reuse 12g), live, compare (`/v1/mandi/compare?crop=` — V16-V17)
- [x] **Profile & Verification** — `ProfileVerificationPage`: `GET|PUT /v1/seller/profile` + trust-tier card (V18)
- Server truths: `/v1/broker/*` reads 403 without the broker role (degrade); requirement POST is open (201), its GET gated; movers 501 — parity behaviour documented in `docs/07`.
- Tests: `test/vyapari_landing_test.dart` (6) + `test/vyapari_module_test.dart` (7) + Playwright `test_vyapari.py` (22 checks ×2)

---

## 8. Equipment Owner Module (persona key: `equipmentOwner`)

App entry: **`EquipmentOwnerLandingScreen`** (`lib/screens/equipment/`) — farmer landing layout, purple `#7B1FA2`; routed from `HomeScreen` + all persona-switch callbacks. All 5 §3.5 surfaces live (2026-12-08).

- [x] **Dashboard** — `EquipmentDashboardPage` (`owner/dashboard` E1; `analytics`/`maintenance` 402-degraded; `tds-statements` E17)
- [x] **My Equipment** — `MyEquipmentPage` (fleet E4-E5, add/edit 422-fields, pricing rules E6)
- [x] **Equipment Schedule** — `EquipmentSchedulePage` (slots via the farmer module's `getEquipmentSlots` 7b — E7)
- [x] **Booking Request** (singular) — `EquipmentBookingRequestsPage` (requests + pending merged; approve/reject-with-reason/counter — E8-E11)
- [x] **Progress Status** — `EquipmentProgressStatusPage` (execution E12-E13, check-in, invoice, chat-room GET → `ChatThreadPage`, damage claims E16, TDS row)
- Server truths: `owner/maintenance`/`analytics` 402 (free plan), `my-bookings` 403 (renter-side) — documented in `docs/08`.
- Tests: `test/equipment_owner_landing_test.dart` (5) + `test/equipment_owner_module_test.dart` (7) + Playwright `test_equipment_owner.py` (16 checks ×2)

---

## 9. Milk Vendor Module (persona key: `milkVendor` — canonical web/server ID `milkSeller`)

App entry: **`MilkVendorLandingScreen`** (`lib/screens/milk_vendor/`) — farmer landing layout, dairy cream/gold; routed from `HomeScreen` + all persona-switch callbacks. All 9 §3.6 surfaces live (2026-12-09); `serverProfileType('milkVendor') → 'milkSeller'` (server dropped the `milkVendor` alias).

- [x] **Dashboard** (website parity 2026-12-10) — `MilkDashboardPage`: eight stat cards (Scheduled today/Delivered/Milk delivered/Collection value/Active clients/Open bills/Outstanding/Billed this month) + Due today card + Go-to grid (MV1/MV3/MV4/MV10; KYC-gated degrade)
- [x] **Todays Schedule → Vendor Desk** (5 tabs, website `VendorDesk` parity) — `TodaysSchedulePage`: Today (date chip + shift + Refresh + summary chips + punch rows + idempotent bulk save, MV7-MV9) · Clients (`MilkClientsPage` embedded) · Bills (`MilkBillsPage` embedded) · Milk & Rates (`MilkAndRatesPage` embedded) · **Settings** (business profile + billing defaults → `PUT /profile`, MV3)
- [x] **Clients** — `MilkClientsPage` (CRUD + pause/resume/**deactivate** + calendar, MV4-MV6; `embedded` mode for desk tabs)
- [x] **Bills & Payments** — `MilkBillsPage` (bills + Share Link/**PDF**/**Share Event** + payments + void, MV10-MV13, MV12b; `embedded` mode)
- [x] **Milk and Rates** — `MilkAndRatesPage` (products + append-only rates, MV14-MV15; `embedded` mode)
- [x] **Punch Sheet → Milk Seller Desk** (4 tabs, website `MilkSellerDesk` parity) — `MilkPunchSheetPage`: Clients (Delivery Clients N) · Deliveries (from/to range `GET /deliveries?from&to`, entries, **Bulk Mark Day** sheet, corrections with mandatory reason) · Bills (`MonthlyBillingPage` embedded — Generate Bill) · Analytics (`MilkAnalyticsPage` embedded)
- [x] **Customer Passbook** — `CustomerPassbookPage`: website parity — the SAME Milk Seller Desk, titled "Customer Passbook", opening on Clients (Delivery Clients N + full Add Client); old ledger retired
- [x] **Monthly Billing and Pay** — `MonthlyBillingPage`: standalone = the desk titled "Monthly Billing and Pay" on the Bills tab (`embedded` body: preview → generate → share/cancel; client dropdown hoisted to state — was never enabled)
- [x] **Delivery Analytics** — `MilkAnalyticsPage`: standalone = the desk titled "Delivery Analytics" on the Analytics tab (`embedded` body: Month Liters + delivered days, Billed/Collected/Outstanding, Top clients, 6-month trend; `GET /v1/milk-seller/analytics[?month=]` — the milk-vendor analytics route does not exist)
- Infra: `_sendJson` PATCH support added (was silently GET); API params `shift`/`from`/`to`/`month`. Server truths in `docs/09`.
- Tests: `test/milk_vendor_landing_test.dart` (5) + `test/milk_vendor_module_test.dart` (11) + Playwright `test_milk_vendor.py` (rewritten 2026-12-10)

---

## 10. Gurukul Instructor Module (persona key: `instructor`)

App entry: **`InstructorLandingScreen`** (`lib/screens/instructor/`) — farmer landing layout, cyan `#0097A7`; routed from `HomeScreen` + all persona-switch callbacks. **All 10 §3.9 surfaces live (2026-12-09) — the 9 finalized personas are all implemented; the generic stub landing has no roster persona left.** Home "All Services" grid + See-all sheet trimmed (2026-12-10) to the 4 core surfaces — Dashboard · Academic Studio · Course Builder · Batches & Questions (website sidebar parity); Course Catalog / Certificates / Assignments / Batches / Teacher Chat / Students Roster / Enrollment Requests removed from the home (pages stay, reachable via Academic Studio → Console Modules).

- [x] **Dashboard** — `InstructorDashboardPage`: three stat cards only (My courses / Students / Open enquiries, amber-accented) + **Go to** grid (Academic Studio · Course Builder · Batches & Questions). **No earnings block** (website parity). Data: `teachers/courses/mine` + `/students` + `/enquiries` (I2/I5/I6; 403-degraded on non-instructor sessions)
- [x] **Academic Studio** — `AcademicStudioPage` (website console-home parity): Create Course + **Learner view** (→ `CoursesPage` catalog), My Courses list, **Console Modules** grid — Enrollment Requests · Course Learners · Questions Desk · Live Sessions · Assignments · Certificates
- [x] **Create Course sheet** — `InstructorCreateCourseSheet` (shared Studio+Builder): title\* / Crop-topic / Language / Access (free|paid) / Listed price (INR)\* → **`POST /v1/courses`** (`createCourse`, academy module; website's `courses.create`), then builder opens
- [x] **Course Builder** — `CourseBuilderPage`: Create Course + Learner view, modules sheet, edit dialog, **Submit for Review** + **Publish/Unpublish** (`setCourseStatus` PUT status; CourseStatus: draft/pendingReview/published/unpublished/rejected/archived), duplicate/delete (I3-I4)
- [x] **Batches & Questions** — `BatchesQuestionsPage` (questions + answers composer, batches; I7/I9)
- [x] **Routed tools** — Enrollment Requests (accept/counter/quote) · Students Roster/Course Learners (+certificate issue) · Teacher Chat (rooms → `ChatThreadPage`) · Batches/Live Sessions (tab) · Assignments (grade 0-100) · Certificates (verify/revoke) — I5/I6/I8/I10/I12
- Student-side academy (catalog/My Learning/questions/chat) already live in shared `CoursesPage` (docs/01) — reused, not duplicated.
- Tests: `test/instructor_landing_test.dart` (4) + `test/instructor_module_test.dart` (8, incl. create-sheet POST body) + Playwright `test_instructor.py` (30 checks ×2, 2026-12-10 restructure)

---

## Permissions & Privacy (app-shell)

- [x] **Permissions & Privacy page** — `lib/screens/settings/permissions_settings_page.dart`; Camera / Photos & Files / Location / Microphone with purpose mapping, live statuses via `permission_handler` (mobile), Allow + Fix-in-settings actions, lifecycle-resume re-check; web = browser-managed rows with Try-it + lock-icon guidance. Entry: User Profile settings; dev route `/permissions`.
- Platform declarations: AndroidManifest `RECORD_AUDIO` / `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` / `READ_MEDIA_IMAGES` (+legacy `READ_EXTERNAL_STORAGE` maxSdk 32); Info.plist `NSMicrophoneUsageDescription` / `NSLocationWhenInUseUsageDescription` (camera/photos already present).
- Tests: `test/permissions_settings_test.dart` (3 — mocked permission platform channel: granted/denied/permanently-denied chips, Allow refresh flow) + live Playwright web checks 10/10.
- [x] **First-launch Permissions Onboarding** — `lib/screens/onboarding/permission_onboarding_screen.dart`; shown exactly once per install, gated by `StorageService.hasPermissionsOnboarding()` / `markPermissionsOnboardingDone()` (`agrovercity_permissions_onboarding_done` pref). Wired in `SplashScreen` — the picked destination (dashboard / registration / login) is wrapped in the onboarding and forwarded on Continue/Skip via pushReplacement. Intro header + the four permission rows (metadata now shared: `lib/utils/app_permissions.dart` is the single source for both this screen and the settings page). Mobile: "Allow all" batch request (`[permissions].request()`) with per-row status chips + Fix-in-settings for permanentlyDenied; web: browser-managed chips + Try-it guidance. Both Continue and Skip mark the flag; everything stays editable in Settings > Permissions & Privacy.
- Tests: `test/permission_onboarding_test.dart` (3 — row/purpose/chip rendering, Allow-all refresh, Continue persistence+forward) + `splash_flow_test.dart` gate cases (2: Continue & Skip; all older splash cases seed the done-flag) + live Playwright web checks (`test_permission_onboarding.py`).

---

## Cross-cutting (used by multiple modules)

- Chat rooms: `POST /v1/broker/deals/{deal_id}/chat-room`, `POST /v1/land/leases/{lease_id}/chat-room`, `GET /v1/equipment/bookings/{booking_id}/chat-room`, `GET /v1/dairy/purchases/{purchase_id}/chat-room`
- Contracts / e-sign: `/v1/contracts/{contract_id}/accept`, `POST /v1/land/leases/{lease_id}/esign`, `POST /v1/equipment/bookings/{booking_id}/contract/esign`, `POST /v1/dairy/purchases/{purchase_id}/contract/esign`
- Receipts / PDFs: payments, land rent, seller invoices, milk bills, equipment invoices (listed per module)
- Disputes: farmer deals, broker deals, equipment bookings, land leases (listed per module)

## Suggested build order

1. **Foundation:** real auth token per persona + `GET /v1/users/me/dashboard/{profile_type}` for each persona dashboard tile.
2. **Milk Vendor** (self-contained `/v1/milk-vendor/*`, clear screens: today → punch → bills → payments).
3. **Farm Landlord** (`/v1/land/*` listings → requirements → lease requests).
4. **Agri Vyapari** (`/v1/broker/*` + market lots browse + mandi vyapari-rates).
5. **Farmer stubs** (Rent Machinery, Book Vehicle, Vyapari Requirements, Rent Land, My Connections) — reuse equipment/transport/land/broker endpoints above.
6. **Agri Market Seller** (`/v1/seller/*`).
7. **Woman Hub** (`/v1/women/*` + `/v1/women-hub/*`).
8. **Transporter & Gurukul Instructor** (`/v1/transport/*`, `/v1/courses*`).
9. **Wire real data** into existing mock-backed common screens (payments, ratings, saved/following, AI advisor, climate & water).
