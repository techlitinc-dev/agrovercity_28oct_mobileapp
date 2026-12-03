# Agrovercity Mobile App — Module-wise Implementation Plan

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`
Web app (feature parity reference): `http://65.20.92.22:5173/`

Feature scope source: `mainfeatures.md` (finalized 9 personas + common features, derived from the web frontend code). Web surfaces outside that scope (Nursery, Exporter, Direct Buyer, Gaushala, Cold Storage, Superadmin, Agri Broker) are not tracked here.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

**Auth note:** all endpoints need `Authorization: Bearer <token>` from `POST /v1/auth/login` (persona + MPIN) or OTP flow. Persona activation: `POST /v1/users/me/profiles/{profile_type}/activate` with `profile_type` ∈ `farmer`, `seller`, `transporter`, `womenShg`, `equipmentOwner`, `instructor`, `landlord`, `milkVendor`, `vyapari`.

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
- [x] Registration wizard — `POST /v1/auth/register`, `POST /v1/auth/registration/profile`, `POST /v1/auth/registration/complete`
- [x] Token refresh / logout — `POST /v1/auth/refresh`, `POST /v1/auth/logout`
- [x] Profile list / switch / activate — `GET /v1/users/me/profiles`, `POST /v1/users/me/profiles/{profile_type}/activate`
- [ ] Link new profile — `POST /v1/users/me/profiles` (body: `profileType`)
- [ ] Persona setup during onboarding — `PUT /v1/users/me/persona-setup`
- [ ] Per-persona dashboard payload — `GET /v1/users/me/dashboard/{profile_type}`
- [ ] KYC — `GET /v1/kyc/me`, `GET /v1/kyc/status`, `POST /v1/kyc/sessions`, `POST /v1/kyc/sessions/{session_id}/aadhaar-otp`, `POST /v1/kyc/sessions/{session_id}/aadhaar-verify`, `POST /v1/kyc/cases/{case_id}/docs/{doc_id}/upload`

---

## 1. Ecosystem Hub (common features — all personas)

App entry: menu sheet (`lib/models/menu_tool_item.dart` → `lib/widgets/menu_feature_views.dart`) + profile screens.

- [x] **Agri Market** (tile "Shopping Mall")
  - `GET /v1/products`, `GET /v1/products/{product_id}`, `GET/POST /v1/products/{product_id}/reviews`
  - `GET /v1/dairy-products`, `POST /v1/dairy-products/{product_id}/order`
  - `GET /v1/market/lots/browse`, `GET /v1/market/lots/{lot_id}`
- [x] **Courses** — `GET /v1/courses`, `GET /v1/courses/recommendations`, `GET /v1/courses/{course_id}`, `POST /v1/courses/{course_id}/enroll`, `GET /v1/courses/{course_id}/learn`, `POST /v1/courses/{course_id}/lessons/{lesson_id}/progress`, `GET /v1/courses/my-learning`
- [x] **Agriculture News & Audio** — `GET /v1/news`
- [x] **Payment & Transactions** (profile screen)
  - [ ] Wire real data: `GET /v1/payments/transactions`, `POST /v1/payments/order`, `POST /v1/payments/razorpay/order`, `POST /v1/payments/razorpay/verify`, `GET /v1/payments/{payment_id}/receipt.pdf`, `POST /v1/payments/{payment_id}/refund-request`
- [x] **Ratings & Reviews** (profile screen)
  - [ ] Wire real data: `POST /v1/ratings`, `GET /v1/ratings/mine`, `GET /v1/ratings/given`, `GET /v1/ratings/pending`, `POST /v1/ratings/{rating_id}/reply`
- [x] **Saved & Following** (profile screen)
  - [ ] Wire real data: `GET /v1/users/me/follows`, `POST/GET /v1/saved-searches`, `POST /v1/saved-searches/{search_id}/alerts`
- [~] **AI Analysis** (web canonical label; doc previously "AI Advisor", app tile "AI Analytics" + farmer AI Bot sheet)
  - `POST /v1/chatbot/messages`, `GET /v1/chatbot/history`, `GET /v1/chatbot/experts`, `POST /v1/chatbot/expert-handoff`, `GET/POST /v1/chatbot/expert-tickets/{ticket_id}/messages`
  - `GET /v1/advisory/articles`, `GET /v1/advisory/pest-radar`, `POST /v1/ai-power/advisory/spray-window`, `GET /v1/ai-analysis`
- [x] **Government Schemes** — `GET /v1/schemes`, `GET /v1/schemes/matches`, `GET /v1/schemes/{scheme_id}`, `POST /v1/schemes/{scheme_id}/apply`, `POST /v1/schemes/deadline-reminders`
- [~] **Climate** (web canonical label; doc previously "Climate & Water", stub tile added)
  - `GET /v1/weather`, `GET /v1/water/schedule`, `GET /v1/water/groundwater`, `GET /v1/water/canal-rotation`, `POST /v1/water/pmksy-calculator`
  - `GET /v1/climate/carbon-potential`, `GET /v1/climate/resilient-varieties`, `POST /v1/climate/enrollments`
- [x] **My Land Records (7/12)** — `GET /v1/land-records/search`, `GET /v1/land-records/{record_id}/pdf`, `POST /v1/land-records/{record_id}/import`
- [x] **My Diary** — `GET/POST /v1/diary/entries`, `PUT/DELETE /v1/diary/entries/{entry_id}`, `POST /v1/diary/entries/{entry_id}/photos`, `POST /v1/diary/receipt-scan`, `GET /v1/diary/analytics/summary`, `GET /v1/diary/report`
- [x] **AI Crop Scanner** — `POST /v1/advisory/disease-scan`, `GET /v1/advisory/disease-scans`, `DELETE /v1/advisory/disease-scans/{scan_id}`
- [x] **Tree Plantation** — `GET /v1/tree/biofuel`, `GET /v1/tree/schemes`, `GET /v1/tree/species-suitability`, `POST /v1/tree/plantations`, `GET /v1/tree/plantations/mine`, `POST /v1/tree/plantations/{plantation_id}/logs`, `POST /v1/tree/carbon/estimate`, `GET /v1/tree/ngos`, `POST /v1/tree/ngos/{ngo_id}/sapling-request`
- [x] **Invite & Earn** (tile "Refer & Earn") — `GET /v1/referrals/summary`, `POST /v1/referrals/invite`, `GET /v1/referrals`
- [x] **Ads & Promotions** (tile "Advertisement") — `GET /v1/ads/active`, `POST /v1/ads`, `GET /v1/ads/mine`, `GET /v1/ads/{ad_id}/analytics`, `POST /v1/ads/{ad_id}/click`, `POST /v1/ads/{ad_id}/impression`
- [x] **Profit & Loss** — `GET /v1/pnl/dashboard`, `GET /v1/pnl/summary`, `GET /v1/pnl/crops`, `POST /v1/pnl/crops/{crop_id}/expenses`, `POST /v1/pnl/break-even`, `GET /v1/pnl/report.pdf`
- [x] **Coins & Rewards** (tile "Coins & Rewards") — `GET /v1/gamification/status`, `GET /v1/gamification/ledger`, `GET /v1/gamification/rewards`, `POST /v1/gamification/redeem`, `GET /v1/gamification/leaderboard`
- [~] **Women Hub** (stub tile added → points to Women Hub persona module)
  - Discovery side: `GET /v1/women-hub/businesses`, `GET /v1/women-hub/businesses/{business_id}`, `POST /v1/women-hub/businesses/{business_id}/orders`, `POST /v1/women-hub/businesses/{business_id}/enquiries`, `GET /v1/women-hub/orders`

---

## 2. Farmer Module (persona key: `farmer`)

App entry: `lib/screens/farmer_landing_screen.dart` — every tile pushes a dedicated page under `lib/screens/farmer/` (shared scaffold `farmer_page_common.dart`, whose app bar carries a refresh button wired to each page's `onRefresh` reload); bottom-sheet modals were replaced by pages in the Dec-2026 parity pass.

- [x] **Dashboard** (Farmer Cockpit) — `FarmerCockpitPage` — web `/farmer` (FarmerHome) parity: overview cards (Active Lots / Mandi Rates N-Commodities / Booked Transport / Coins & Rewards), quick actions (AI Crop Doctor, Post Crop Lot, Book a Vehicle, Rent Yantra, Farm Diary), Buyers Are Looking For Your Crops (top-3 `GET /v1/demands/matches`), Nearby Mandi Live Rates (top-3 + Full Analytics link), Today's Farm Action (N/M Done; `POST /v1/tasks/{id}/done|dismiss`; KYC-upload tasks surface here), Agronomist Advisory — one-shot `GET /v1/dashboard/home` with `/v1/mandi/vyapari-rates`, `/v1/intelligence`, `/v1/tasks/today` fallbacks + identity/telemetry from `GET /v1/users/me/dashboard/farmer`
- [x] **Farm Diary** (`FarmDiaryPage`, cockpit quick action, web `/farmer/diary`) — P&L cards from `GET /v1/diary/analytics/summary`, entries from `GET /v1/diary/entries`, Add Entry dialog (8 types, per-type categories, trade crop/party) → `POST /v1/diary/entries`, delete → `DELETE /v1/diary/entries/{id}`
- [x] **My Crops** — `MyCropsPage` (tabs My Crops / NPK Calculator) — `GET /v1/farmer/crops`, `PATCH /v1/farmer/crops/{cycle_id}`
  - Fertiliser Recommendation (NPK): N/P/K (kg/ha) + crop + soil form → `POST /v1/advisory/npk` → Urea/DAP/MOP kg-per-acre result card (web parity: `/farmer/crops` NPK Calculator tab)
- [x] **AI Crop Plan** — `AiCropPlanPage` (tabs Plan My Season / My AI Plans)
  - Plan My Season: soil + irrigation + plot size + district + season (calendar auto-detect) + crop-history chips → `POST /v1/advisory/crop-plan` → 2–3 option cards (variety, rationale, profit, sowing window / duration / water / yield / cost / market outlook, risks, task checklist) + Profit/Revenue/Cost comparison bars; confirm via `POST /v1/advisory/crop-plan/confirm` → real crop cycle + scheduled tasks
  - My AI Plans: `GET /v1/farmer/crops` where `fromPlanner == true` — stage chip, Duration/Yield/Est. Profit tiles, expandable plan details, "Update stage in My Crops" link; stats row (plan count, season, Σ planned profit). AI upstream 60–90 s live (timeout 150 s, repeats server-cached); old static mock removed
- [x] **AI Doctor** — `AiCropDoctorPage` — web `/farmer/crop-doctor` 3-step parity: scan-mode cards (Leaf Disease / Insect-Pest / Nutrient Deficiency / Weed / Full Checkup) → photo (camera/gallery, ≤ 5 MB) → crop (crops-suggest autocomplete + 8 quick chips + Others) → `POST /v1/advisory/disease-scan` (multipart, 90 s, per-mode progress) → result card (severity, confidence, Treatment Plan tabs All/Biological/Chemical/Organic, preventive care, safety, .txt download + WhatsApp share) + Recent Field Scans history — `GET /v1/advisory/disease-scans`, `DELETE /v1/advisory/disease-scans/{scan_id}`, `GET /v1/reference/crops-suggest`, `GET /v1/advisory/pest-radar`
- [x] **Rent Machinery** (`RentMachineryPage`, tabs Find Equipment / My Requests (N)) — web `EquipmentRentalView` parity: toolbar (search debounce, All types, Any operator option, District / area, mm/dd/yyyy date, sort Latest/Rate/Next available), machine cards (Verified Owner, location · by owner, ₹N/acre|/hr via `pricingUnit`, Operator row, Next Available "Ask owner", View Details + Request Equipment), request status chips (All · Pending · Accepted / Upcoming · Completed · Declined / Cancelled)
  - Browse/book: `GET /v1/equipment` (`type`/`q`/`district`/`operator`), `GET /v1/equipment/{equipment_id}/slots`, `POST /v1/equipment/{equipment_id}/quote`, `POST /v1/equipment/slots/{slot_id}/book`, `POST /v1/equipment/slots/{slot_id}/waitlist`
  - My side: `GET /v1/equipment/my-bookings`, `POST /v1/equipment/bookings/{booking_id}/cancel`
  - Post Equipment Request (web parity): `POST /v1/equipment/demand-posts`, `GET /v1/equipment/demand-posts/mine`, `DELETE /v1/equipment/demand-posts/{post_id}`
- [x] **My Produce / माझे उत्पादन** (web canonical label; app tile + page title aligned) — `MyProducePage` — web `ProduceLotsView` parity incl. the full **Post New Produce Lot** form (crop search via crops-suggest, variety, quantity, 4 quality grades, expected price, village/taluka, harvest date, pickup gate, produce photo upload → `LotRequest`; KYC-gated server-side with the web's KYC message) — `POST/GET /v1/market/lots`, `GET /v1/market/lots/{lot_id}`, `PUT /v1/market/lots/{lot_id}`, `POST /v1/market/lots/{lot_id}/submit-for-review`, `POST /v1/market/lots/{lot_id}/mark-sold`, `POST /v1/market/lots/{lot_id}/relist`, `GET /v1/market/lots/{lot_id}/offers`, `POST /v1/offers/{offer_id}/accept`, `POST /v1/offers/{offer_id}/reject`, `GET /v1/reference/crops-suggest`, `POST /v1/uploads`
- [x] **Vyapari Requirements / व्यापारी मागण्या** (`VyapariRequirementsPage`, tabs Matches your crops / All requirements / My Applications (N) — web `BuyerDemandsView` parity: filter toolbar Crop/District/supply basis/Min q/Max q/supply date → `GET /v1/demands/browse`; applications with Browse requirements + status chips All/Submitted/Contacted/Deal completed/Closed → `GET /v1/leads/mine?filter=received&source=demand`, withdraw via `PATCH /v1/leads/{id}`)
  - Browse demands: `GET /v1/demands/browse` + `GET /v1/demands/matches` (farmer-facing boards; `GET /v1/broker/buyer-requirements` is broker-role only), apply via `POST /v1/leads` + `GET /v1/leads/mine`, respond via deals: `GET /v1/farmer/deals`, `POST /v1/farmer/deals/{deal_id}/accept`, `POST /v1/farmer/deals/{deal_id}/respond`, `GET/POST /v1/farmer/deals/{deal_id}/messages`
- [x] **Rent Land** (`RentLandPage`, tabs Browse Land / My Needs / My Leases)
  - Browse: `GET /v1/land/listings` (farmer-facing; `/v1/land/requirements/browse` is landlord-only), post needs: `POST /v1/land/requirements` (KYC-gated), `GET /v1/land/requirements/mine`
  - Lease flow: `POST /v1/land/lease-requests`, `GET /v1/land/lease-requests/mine`, `GET /v1/land/leases`, `POST /v1/land/leases/{lease_id}/payments`
- [x] **My Connections** (`MyConnectionsPage`)
  - `GET /v1/farmer/deals`, `GET /v1/leads/mine` (sent/received — web `MyConnectionsView` parity), `GET /v1/users/me/follows`, chat rooms via `POST /v1/broker/deals/{deal_id}/chat-room`
- [x] **Mandi Prices** (`MandiPricesPage`, tabs Prices (N) / My Alerts (N)) — web `/farmer/mandi` parity: meta strip (Reported · District · Source · Records · Refresh), district + Apply, commodity search, All mandis/varieties/grades filters, sort (Highest/Lowest modal, A–Z), watchlist star toggle + per-row watch/alert actions, My Price Alerts CRUD — `GET /v1/mandi/live`, `GET /v1/mandi/live/filters`, `POST /v1/mandi/live/refresh`, `GET/POST/DELETE /v1/mandi/watchlist*`, `GET/POST/DELETE /v1/price-alerts*`, `GET /v1/mandi/prices`, `GET /v1/mandi/prices/history`, `GET /v1/mandi/compare`, `GET /v1/mandi/forecast`
- [x] **Book Vehicle** (`BookVehiclePage` + `TransportBookingDetailPage`, status chips All/Ongoing/Upcoming/Previous/Cancelled)
  - `POST /v1/transport/fare-estimate` (indicative local estimate while the server fare table is unseeded), `POST/GET /v1/transport/bookings`, `GET/PATCH /v1/transport/bookings/{booking_id}`, `GET /v1/transport/bookings/{booking_id}/pod-otp`, `POST /v1/transport/bookings/{booking_id}/confirm-delivery`, `POST /v1/transport/bookings/{booking_id}/cancel`
- [⛔] **Agri Export desk** — web-only routed extra (`/farmer/export/*`); removed from the app (no sidebar entry on the web) — endpoints remain documented: `GET /v1/exporter/opportunities`, `POST /v1/exporter/rfqs/{rfq_id}/applications`, `GET /v1/exporter/applications/mine`, `GET /v1/exporter/connections/mine`, `GET/PUT /v1/exporter/readiness/mine`
- [⛔] **Post to Buyers** — web-only routed extra (`/farmer/post-to-buyers`); removed from the app — reuses `POST/GET /v1/market/lots`
- [⛔] **Coins page** — web-only routed extra (`/farmer/coins`); removed from the app — the cockpit **Coins & Rewards** overview card stays as a display-only live balance from `GET /v1/gamification/status`

---

## 3. Woman Hub Module (persona key: `womenShg`)

App entry: stub grid in `lib/screens/persona_landing_screen.dart` (menu in `lib/models/persona_menu.dart`).

- [~] **Dashboard** — `GET /v1/women/dashboard`
- [~] **My Business & Management** — `POST/GET /v1/women/businesses`, `GET/PUT/DELETE /v1/women/businesses/{business_id}`, `POST .../pause`, `POST .../resume`
- [~] **Kitchen Garden Planner** — `GET/POST /v1/women/garden-plans`, `PUT /v1/women/garden-plans/{plan_id}`, `GET /v1/women/garden-templates`, `GET/POST /v1/women/garden-crops`, `POST /v1/women/garden-crops/{crop_id}/stage`, `POST .../yield`, `POST .../reminders`
- [~] **Home Enterprise Income** — `GET/POST /v1/women/home-enterprise`, `POST /v1/women/home-enterprise/{line_id}/entries`, `POST .../expenses`, `GET /v1/women/home-enterprise/ledger`, `GET /v1/women/home-enterprise/graph`, `GET /v1/women/home-enterprise/export`
- [~] **Requirements / Demand Board** — `GET /v1/women-hub/businesses`, `GET /v1/women-hub/enquiries`, `POST /v1/women/businesses/enquiries/{enquiry_id}/respond`
- [~] **My Orders & Track** — `GET /v1/women-hub/orders`, `POST /v1/women-hub/orders/{order_id}/cancel`, seller side `GET /v1/women/businesses/{business_id}/orders`, `POST /v1/women/businesses/orders/{order_id}/status`
- [~] **My Seller Store** — `POST /v1/women/businesses/{business_id}/products`, `PUT/DELETE .../products/{product_id}`, `GET/POST .../customers`, `POST .../customers/{customer_id}/records`
- [~] **Discover Woman Hub Businesses** — `GET /v1/women-hub/businesses`, `GET /v1/women-hub/businesses/{business_id}`, `POST .../rate`
- [~] **Business Profile / Store** — `GET/PUT /v1/women/businesses/{business_id}`
- [~] **Post Buy Demand** — `POST /v1/women-hub/businesses/{business_id}/enquiries`, `POST /v1/women-hub/businesses/{business_id}/orders`
- [~] **Post Requirement** — same demand-board endpoints (`/v1/women-hub/enquiries`)
- [~] **Chat** — enquiry threads (`/v1/women/businesses/{business_id}/enquiries`); generic chat-room endpoints where available

---

## 4. Agri Market Seller Module (persona key: `seller`, tile title "Vyapari")

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

- [~] **Dashboard** (web canonical label; doc previously "Seller Dashboard") — `GET /v1/seller/dashboard`, `GET /v1/seller/cashflow`, `GET /v1/seller/forecast`
- [~] **Shop Profile** (web canonical label; doc previously "Seller Profile & Shop KYC") — `GET/PUT /v1/seller/profile` + common KYC (`/v1/kyc/*`)
- [~] **My Products** (web canonical label; doc previously "My Products / Inventory") — `POST/GET /v1/seller/products`, `PUT /v1/seller/products/{product_id}`
- [~] **Stock Management** — `GET/POST /v1/seller/stock`, `POST /v1/seller/stock/{stock_id}/adjust`, `POST /v1/seller/stock/from-purchase/{purchase_id}`
- [~] **Orders Received** — `GET /v1/seller/orders`, `PATCH /v1/seller/orders/{order_id}/status`, `POST/GET /v1/seller/bulk-orders`
- [~] **Offers & Discounts** — `POST /v1/seller/rates`, `PATCH /v1/seller/rates/{rate_id}`, `GET /v1/seller/rates/my`
- [~] **Enquiry Management** — `GET /v1/seller/buyers`, `GET /v1/seller/buyer-directory`
- [~] **Quotation Management** — procurement quotes: `GET/POST /v1/seller/procurement`, `POST /v1/seller/procurement/{lot_id}/pay`, `POST /v1/seller/procurement/{lot_id}/payment-status`, `GET /v1/seller/procurement/mine`
- [~] **Bulk Pricing & Product Variants** — `POST /v1/seller/rates` (tiered rates), `POST/GET /v1/seller/bulk-orders`
- [~] **Sales Reports** — `POST/GET /v1/seller/sales`, `GET /v1/seller/sales/{sale_id}/invoice.pdf`, `GET /v1/seller/settlements`, `GET /v1/seller/gst-reports`, `GET /v1/seller/tds-statements`, `GET /v1/seller/ledgers`

---

## 5. Farm Landlord Module (persona key: `landlord`)

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

- [~] **Dashboard** — `GET /v1/land/summary`, `GET /v1/land/analytics`, `GET /v1/land/rent/dues`, `GET /v1/land/profit-dashboard`
- [~] **Post Land Request** — `POST/GET /v1/land/listings`, `GET /v1/land/listings/mine`, `PUT/DELETE /v1/land/listings/{listing_id}`, `POST /v1/land/listings/{listing_id}/photos`, `PUT /v1/land/listings/{listing_id}/availability`, `GET /v1/land/price-suggestion`
- [~] **Land Verification** — `POST /v1/land/listings/{listing_id}/documents`, `POST /v1/land/listings/{listing_id}/verify-documents`, `GET /v1/land-records/search`
- [~] **Requirement Requests** — `GET /v1/land/requirements/browse`, `POST /v1/land/requirements/{requirement_id}/respond`, `GET/POST /v1/land/lease-requests`, `POST /v1/land/lease-requests/{request_id}/accept|reject|counter`
- [~] **My Connections** — `GET /v1/land/leads`, `POST /v1/land/leads/{lead_id}/status`, `POST /v1/land/leases/{lease_id}/chat-room`
- Lease lifecycle (supporting): `GET/POST /v1/land/leases`, `POST .../esign`, `POST .../escrow/fund`, `GET/POST .../milestones`, `POST .../milestones/{index}/release`, `POST .../renew`, `POST .../terminate`, `GET .../ledger`, `POST .../disputes`, `GET /v1/land/settlements`, `GET /v1/land/rent-payments/{payment_id}/receipt`

---

## 6. Transporter Module (persona key: `transporter`)

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

- [~] **Dashboard** — `GET /v1/users/me/dashboard/transporter`, `GET/PUT /v1/transport/profile`
- [~] **Vehicles and Drivers** — `GET/POST /v1/transport/vehicles`, `GET /v1/transport/vehicles/my`, `PUT/DELETE /v1/transport/vehicles/{vehicle_id}`, `PUT /v1/transport/vehicles/{vehicle_id}/availability`, `POST /v1/transport/vehicles/{vehicle_id}/location`, `GET /v1/transport/vehicles/{vehicle_id}/calendar`
- [~] **Booking Requests** — `GET/POST /v1/transport/bookings`, `GET/PATCH /v1/transport/bookings/{booking_id}`, `POST .../accept`, `POST .../reject`, `GET .../pod-otp`, `POST .../verify-pod-otp`, `POST .../confirm-delivery`
- Supporting (loads/bidding): `POST /v1/transport/loads/{load_id}/accept-bid`, `POST /v1/transport/fare-estimate`

---

## 7. Agri Vyapari Module (persona key: `vyapari`)

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

- [~] **Dashboard** — `GET /v1/broker/dashboard`, `GET /v1/broker/trust-tier`, `GET /v1/broker/commissions`, `GET /v1/broker/settlements`
- [~] **Find Produce** — `GET /v1/market/lots/browse`, `GET /v1/market/lots/{lot_id}`, `GET /v1/market/lots/{lot_id}/offers`, `POST /v1/offers/{offer_id}/accept`
- [~] **Post Requirement** — `POST/GET /v1/broker/buyer-requirements`, `POST /v1/broker/buyer-requirements/{requirement_id}/respond`
- [~] **My Connections** — `GET/POST /v1/broker/leads`, `PUT/DELETE /v1/broker/leads/{lead_id}`, `GET /v1/broker/deals`, `POST /v1/broker/deals/{deal_id}/chat-room`
- [~] **Mandi Prices** — `GET /v1/mandi/vyapari-rates`, `GET /v1/mandi/live`, `GET /v1/mandi/prices`, `GET /v1/mandi/compare`, `GET /v1/mandi/analytics/movers`
- Deal lifecycle (supporting): `POST/GET /v1/broker/deals`, `GET/PUT/DELETE /v1/broker/deals/{deal_id}`, `POST .../milestones`, `POST .../payment-capture`, `POST .../release-payout`, `GET .../contract`, `GET .../receipt`, `POST .../disputes`

---

## 8. Equipment Owner Module (persona key: `equipmentOwner`)

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

- [~] **Dashboard** — `GET /v1/equipment/owner/dashboard`, `GET /v1/equipment/owner/analytics`, `GET /v1/equipment/owner/maintenance`
- [~] **My Equipment** — `GET/POST /v1/equipment`, `PUT /v1/equipment/{equipment_id}`, `PUT /v1/equipment/{equipment_id}/pricing-rules`, `GET /v1/equipment/owner/fleet`
- [~] **Equipment Schedule** — `GET /v1/equipment/{equipment_id}/slots`, availability via pricing-rules/slots
- [~] **Booking Request** — `GET /v1/equipment/owner/requests`, `GET /v1/equipment/bookings/pending`, `POST /v1/equipment/bookings/{booking_id}/approve`, `POST .../reject`, `POST .../counter`, `GET /v1/equipment/my-bookings`
- [~] **Progress Status** — `GET/POST /v1/equipment/bookings/{booking_id}/execution`, `POST .../check-in`, `GET .../invoice`, `POST .../payments`, `GET .../contract/pdf`, `POST .../disputes`
- Supporting: damage claims `GET/POST /v1/equipment/owner/damage-claims`, `POST .../resolve`; TDS `GET /v1/equipment/owner/tds-statements`

---

## 9. Milk Vendor Module (persona key: `milkVendor`)

App entry: stub grid in `lib/screens/persona_landing_screen.dart`. All under `/v1/milk-vendor/*`.

- [~] **Dashboard** — `GET /v1/milk-vendor/today`, `GET /v1/milk-vendor/analytics`, `GET /v1/milk-vendor/profile` (`PUT` to update)
- [~] **Todays Schedule** (canonical web label, no apostrophe as-is; doc previously "Today's Schedule") — `GET /v1/milk-vendor/today?date=`, record via `POST /v1/milk-vendor/deliveries` or `POST /v1/milk-vendor/deliveries/bulk` (one-call day save, idempotent)
- [~] **Clients** — `GET/POST /v1/milk-vendor/clients`, `GET/PATCH /v1/milk-vendor/clients/{client_id}`, `POST .../pause`, `POST .../resume`, `POST .../deactivate`, `GET .../calendar`
- [~] **Bills & Payments** — `POST /v1/milk-vendor/bills/preview`, `POST/GET /v1/milk-vendor/bills`, `GET /v1/milk-vendor/bills/{bill_id}`, `GET .../pdf`, `POST .../share-link`, `GET/POST /v1/milk-vendor/payments`, `POST /v1/milk-vendor/payments/{payment_id}/void`
- [~] **Milk and Rates** — `GET/POST /v1/milk-vendor/products`, `PATCH /v1/milk-vendor/products/{product_id}`, `GET/POST /v1/milk-vendor/rates` (append-only rate rules per product/client)
- [~] **Punch Sheet** — `GET/POST /v1/milk-vendor/deliveries`, `POST /v1/milk-vendor/deliveries/bulk`, `PATCH /v1/milk-vendor/deliveries/{delivery_id}` (correction with mandatory reason)
- [~] **Customer Passbook** — `GET /v1/milk-vendor/clients/{client_id}/calendar`, `GET /v1/milk-vendor/deliveries?clientId=`, `GET /v1/milk-vendor/payments?clientId=`; customer-facing view: `GET /v1/public/milk-bills/{token}` (+ `/pdf`)
- [~] **Monthly Billing and Pay** — `POST /v1/milk-vendor/bills` (generate), `POST .../revise`, `POST .../cancel`, `POST .../share-event`, record payment via `POST /v1/milk-vendor/payments`
- [~] **Delivery Analytics** — `GET /v1/milk-vendor/analytics`

---

## 10. Gurukul Instructor Module (persona key: `instructor`)

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

- [~] **Academic Studio** — `GET /v1/courses/mine`, `GET /v1/courses/purchased/list`, teacher profile via instructor profile endpoints, enquiries `POST /v1/teachers/enquiries/{enquiry_id}/accept`
- [~] **Course Builder** — `POST/GET /v1/courses`, `PUT/DELETE /v1/courses/{course_id}`, `POST .../duplicate`, `POST .../modules`, `PUT/DELETE .../modules/{module_id}`, `POST .../assignments`, `GET .../curriculum`, `POST .../lessons/{lesson_id}/progress`
- [~] **Batches & Questions** — `GET/POST /v1/courses/{course_id}/questions`, `POST .../questions/{question_id}/answers`, `GET /v1/courses/my-questions`, enrollments via `POST /v1/courses/{course_id}/enroll`, progress `GET /v1/courses/{course_id}/progress`
- Supporting: purchases `POST /v1/courses/{course_id}/purchase`, `POST /v1/courses/purchases/verify`, certificate `GET /v1/courses/{course_id}/certificate`, reviews `GET/POST /v1/courses/{course_id}/reviews`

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
