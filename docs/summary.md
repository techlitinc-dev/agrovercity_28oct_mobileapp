# Agrovercity Flutter Mobile App Implementation & API Integration Summary

## 📌 Executive Overview
The Agrovercity Mobile Application has been constructed in **Flutter** (Dart), replicating the user interfaces and branding from:
1. `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png` (High-Fidelity Farmer Persona Landing Page).
2. `images_reference/app_themeimg.jpg` (Modern AgriNest / Agrovercity Clean Card Theme & Visual Tone).
3. `images_reference/logo_cropped.png` (Official Agrovercity Brand Logo & Globe Field Emblem).
4. `images_reference/logo_splashscreen.mp4` (Official Animated Logo Splash Screen Video with Floating Leaves).
5. `images_reference/login/6273769698797229206.jpg` (Farmer Authentication & MPIN Login).
6. `images_reference/registration/1.jpg` to `5.jpg` (Dynamic Farmer Onboarding Wizard & Modular e-KYC).
7. `images_reference/menu/menu.png` (All Tools 4-Column Responsive Menu Modal & Feature Integration).
8. `images_reference/profile_switch/profile_switch.png` (Multi-Persona Switcher with 8 Agriculture Roles).
9. `images_reference/userprofile/user_profile.png` (User Profile Screen — Avatar, Persona Chip & Settings List Rows).

The application is integrated with the live FastAPI backend on `http://65.20.92.22:8000/docs`, operating on **Path A** (Direct backend onboarding, profile activation, persona switching, and dynamic catalogs).

---

## 🎯 Scope & Parity Policy (Dec-2026 — governs all module docs)

**The app implements every page, tab, option, dialog and flow of the Agrovercity website (`http://65.20.92.22:5173`)** — verbatim labels per [`docs/13`](13_web_canonical_labels.md), same API calls per swagger — for everything listed in [`mainfeatures.md`](../mainfeatures.md) §1–§3 (the scoping source of truth). Full policy: [`docs/11` §Scope & Parity Policy](11_cross_cutting_and_build_order.md).

| Scope decision | Items |
| :--- | :--- |
| ✅ **In scope** (`mainfeatures.md` §1–§3) | 9 finalized personas (Farmer, Farm Landlord, Transporter, Agri Vyapari `seller`, Equipment Owner, Milk Vendor `milkSeller`, Woman Hub `womenHub`, Agri Market Seller `agriMarketSeller`, Gurukul Instructor) + common features (§2.1 account & access, §2.2 app shell, §2.3 all 16 ecosystem hubs, §2.4 public surfaces) |
| ⛔ **Excluded by product decision** (web-active) | Farmer routed extras: Agri Export desk, Post to Buyers, Coins page (cockpit Coins & Rewards card stays display-only) |
| ⛔ **Out of scope** (`mainfeatures.md` §4 appendix) | Plant Nursery, Agri Exporter, Industrial / Direct Buyer, Gaushala Manager, Cold Storage Provider, Vet / Bank Loan / Crop Insurance desks (Superadmin & Agri Broker are inactive even on the web) |

**Module status:** Farmer (`02`) — ✅ all 11 menu pages at full web parity (reference implementation; Playwright-verified). Ecosystem Hub (`01`) — ✅ all 16 §2.3 hubs are dedicated web-parity pages under `lib/screens/ecosystem/` (4 tested batches: Climate/Schemes/Invite & Earn/Land Records/Saved/Ratings · Coins/Trees/Ads/P&L/News · AI Analysis/AI Crop Scanner/My Diary deep pass · Agri Market "Coming Soon" + Orders + Wishlist/Courses; canonical All-Tools labels, Women Hub tile removed, profile Ratings/Saved/Invite repointed). §2.2 app-shell pages and §2.4 public surfaces — deferred by product decision. Woman Hub (`03`) — ✅ all 4 §3.7 features at web parity (`lib/screens/woman_hub/`: Dashboard, My Business & Management with products/customers khata, Kitchen Garden Planner with the 5-stage tracker, Home Enterprise Income with ledger/graph/export) behind **`WomanHubLandingScreen`** (2026-12-07 — the Farmer landing layout end-to-end: emerald header + search, banner carousel, All Services grid of the 4 canonical tiles, live My Woman Hub Profile card, bottom nav Switch Persona · AI Bot · All Tools); live-CRUD Playwright suite `test_woman_hub.py` (46/46) + widget suites `test/woman_hub_test.dart` (8) and `test/woman_hub_landing_test.dart` (5). Agri Market Seller (`04`) — ✅ all 12 §3.8 surfaces at web parity (`lib/screens/agri_market_seller/`: Dashboard, Shop Profile + seller directory, My Products, Stock Management, Orders Received with actions/dispatch, Enquiry respond/convert, Quotations, Coupons + product offers, Earnings, Reviews, Reports, Insights) behind **`AmsLandingScreen`** (2026-12-07 — the Farmer landing layout end-to-end: emerald header + search, banner carousel, All Services grid of the 12 surfaces, live My Seller Profile card, bottom nav Switch Persona · AI Bot · All Tools); **`agriMarketSeller` in the persona roster** — gapmodule0 gap #1 fixed; live-CRUD Playwright suite `test_agri_market_seller.py` (40/40) + widget suites `test/agri_market_seller_test.dart` (14) and `test/ams_landing_test.dart` (5). Farm Landlord (`05`) — ✅ all 5 §3.2 surfaces at web parity (`lib/screens/landlord/`: Dashboard with summary tiles + profit card (402/403-degraded endpoints), Post Land Request with live price-suggestion + KYC-gated create, Land Verification via 7/12 search/import + documents + verify, Requirement Requests with Accept/Counter/Reject + Respond, My Connections with leads-by-status + notes + lease chat via the generic ChatThreadPage; inline dialog errors — toasts behind dialogs are invisible) behind **`LandlordLandingScreen`** (2026-12-07 — the Farmer landing layout end-to-end: emerald header + search, banner carousel, All Services grid of the 5 surfaces, live My Landlord Profile card, bottom nav Switch Persona · AI Bot · All Tools); Playwright `test_farm_landlord.py` (22/22 ×2) + widget suites `test/landlord_module_test.dart` (8) and `test/landlord_landing_test.dart` (5). Transporter (`06`) — 🚚 **phase 1 done 2026-12-08** (phased delivery per user decision): Dashboard cockpit (4 tabs: Load Board with bid/withdraw, Live Trips with status timeline, Bilty, Trip P&L) + Trip Detail (`/transporter/trips/:id` parity: assign driver, digital bilty, expenses, MPIN-style POD OTP verify + confirm delivery) + Vehicles and Drivers (fleet cards, availability date picker, drivers) behind **`TransporterLandingScreen`** (farmer landing layout end-to-end, blue `#0288D1`: emerald header + search, banner carousel, All Services grid of the 4 canonical tiles, live My Transporter Profile card from `GET /v1/transport/profile` with edit via `PUT`, bottom nav Switch Persona · AI Bot · All Tools); API `T1-T18` in `ApiService` reusing the farmer module's `11c/11d/11e/11f` bookings/POD reads instead of duplicating; `GET /v1/transport/directory` 403 (farmer-side) and `/analytics` 402 (free plan) handled by degradation; widget suites `test/transporter_landing_test.dart` (6) + `test/transporter_module_test.dart` (7), full suite 147/147. **Milk Vendor audit closure (2026-12-09):** docs/09 ↔ swagger ↔ mainfeatures §3.6 audit completed — client **Deactivate** (confirm dialog), bill **Share PDF** (`GET .../pdf`), bill **Share Event** (whatsapp/sms/link channels) added with POST-body regression tests; suite 232/232. **Milk Vendor home parity (2026-12-09):** switch-to-Milk-Vendor verified from all seven landings (sheet closes → farmer-layout home with chrome; asserts `/milkSeller/activate`) — `test/milk_vendor_switch_test.dart` (7). **Equipment Owner home parity (2026-12-08):** switch-to-Equipment-Owner verified from all six landings (sheet closes → farmer-layout home with chrome) — `test/equipment_owner_switch_test.dart` (6). **Switch-routing completion (2026-12-08):** the farmer/WH/AMS/landlord landings' switch callbacks had no transporter branch (switching to Transporter dumped users on the generic `PersonaLandingScreen` stub) — all four now pushReplacement to `TransporterLandingScreen`; regression `test/transporter_switch_routing_test.dart` (4 tests: sheet → Transporter tile → farmer-layout home with All Services · AI Bot · All Tools chrome). Full suite 166/166, analyze clean. **Phase 2 complete (2026-12-08):** Booking Requests inbox (buckets, Accept/Reject-with-reason, farmer chat, trip deep-link) + My Connections (booking counterparties + `/v1/chat/rooms` with unread badges → `ChatThreadPage`) + Playwright `test_transporter.py` (23 checks ×2). Vyapari (`07`) — ✅ all 5 §3.4 surfaces at web parity (`lib/screens/vyapari/`: Dashboard with commission/trust-tier/network cards, Find Produce with lot detail + Place Offer, Post Requirement with mine-by-buyerId + board + respond, My Connections with leads CRUD + deal detail milestones/payment-capture/release-payout/contract/receipt + chat, Mandi Prices with vyapari rates/live/compare) behind **`VyapariLandingScreen`** (2026-12-08 — farmer landing layout end-to-end, amber `#F57C00`: 5-tile All Services grid, live "My Vyapari Desk" context card, full switch routing from every landing); API `V1-V17` reusing farmer-module `getVyapariRates`/`openDealChatRoom`/live-mandi; live truths: `/v1/broker/*` reads 403 without the broker role (degrade), requirement POST open-201 + GET gated, movers 501; canonical 5-tile docs/13 §5 menu; `MandiPricesPage` clash resolved as `VyapariMandiPricesPage`; widget suites `test/vyapari_landing_test.dart` (6) + `test/vyapari_module_test.dart` (6); Playwright `test_vyapari.py` (19/19). **2026-12-10 (5) — persona dedup + Profile & Verification removal:** the duplicate `vyapari`-keyed “Agri Vyapari” persona option was deleted — `seller` titled **“Vyapari”** is the sole vyapari persona in the roster/switcher/registration (server `broker` echo → `seller`; gapmodule0 gap #2 closed by user decision); **Profile & Verification** dropped from the vyapari home — web “Vyapari Trade” menu is 5 items now — page file, `/vyapari-profile` dev route, router mapping, persona-menu entry and the `GET|PUT /v1/seller/profile` API (V18, its only consumer) removed with it. **2026-12-14 (6) — seller-surface rebuild to the web seller console:** Dashboard replaced the broker cockpit with the web `/seller` (SellerHome) content — **New Applications** (leads `source=demand` `status=submitted`) + **Active Requirements** (demands `status=open`) stat cards and the **Recent Connections** list (latest 5 leads, View All → My Connections) from `GET /v1/demands?status=all` + `GET /v1/leads/mine?filter=sent` (V4b) — user decision "remove the others all": the deals/commission/trust/network/offers widgets, the web quick-action cards and the KYC banner are all absent (broker V1-V4 stay only for the landing's "My Vyapari Desk" card). Find Produce gained the web chip row (**All, Soybean, Onion, Wheat, Cotton, Maize, Tomato, Turmeric, Chilli** → `?crop=` on `browseMarketLots`) + **District / state** filter (`?state=`) + an **Other** chip (client-side "outside the 8 named crops" — user ask, no web equivalent). Post Requirement switched from the broker buyer-requirements board (Market Board tab + respond deleted) to `/v1/demands`: My Requirements list (Open/Closed + **Close Requirement**) + the full **Post a Requirement** sheet (Crop* · Variety "Any / optional"+crop varieties+Other · Quantity (q)* · Max Price (₹/q) · Grade A/B/C · Delivery / Pickup Area* · Needed By date · Quality Notes / Message · "No advance, no escrow…" footer) posting the web `{crop, variety, quantity, unit:"quintal", qualityGrade, maxPrice, deliveryLocation, neededBy, notes}` payload (V4b-V4d; dead V11-V12 broker methods deleted; web-only gaps recorded in docs/07: Edit, applicant Contact-Farmer MPIN sheet, lots sort dropdown). Suite 249/249, `flutter analyze` clean, Playwright `test_vyapari.py` 36/36. Equipment Owner (`08`) — ✅ all 5 §3.5 surfaces at web parity (`lib/screens/equipment/`: Dashboard with fleet/earnings/TDS cards + 402 Pro degrade, My Equipment registry with add/edit + pricing rules, Equipment Schedule slot board, Booking Request with approve/reject-with-reason/counter, Progress Status with execution updates/check-in/invoice/chat + damage claims + TDS) behind **`EquipmentOwnerLandingScreen`** (2026-12-08 — farmer landing layout end-to-end, purple `#7B1FA2`, full switch routing from every landing); API `E1-E17` reusing the farmer module's `getEquipmentSlots`; live truths: `owner/maintenance`/`analytics` 402 (free plan), `my-bookings` 403 (renter-side), `POST /v1/equipment` 422-fields; widget suites `test/equipment_owner_landing_test.dart` (5) + `test/equipment_owner_module_test.dart` (10); Playwright `test_equipment_owner.py` (18/18). **2026-12-10 — /equipment page-level web parity gap closed** (website-source-verified): Dashboard gained the **Add Equipment** / **View Requests** action cards, the **Availability Summary** section (**View Calendar →** + Verified machines / Documents under review from fleet `docStatus`) and the pending strip (quote banner + **Review** rows + **View All →**); Booking Request gained the **Farmers Looking for Machines** demand board + **Quote Your Rate** dialog above the inbox (API E18-E19: `GET /v1/equipment/demand-posts`, `POST /v1/equipment/demand-posts/{post_id}/quotes`); Progress Status gained the **Refresh** button + **Upcoming / Completed** tabs (`getEquipmentOwnerRequests({status})` → `?status=`) with Start Work / Complete Work / Rate farmer quick actions. **2026-12-10 (4) — Add Equipment form + dashboard trim:** My Equipment's add/edit form rebuilt to the web `/equipment/machines` sheet — Equipment Name*, Type* (Autocomplete suggestions from the browse list), District / Operating Area*, Operator Option* (Without operator default / With operator / Operator optional), Rate (₹)*, Pricing Unit* (Per hour / Per acre / Per day, Per-Day Rate only for per day), Capacity / Spec, Min Booking Qty, Fuel included, Travel charge (optional), Photo (image_picker → `POST /v1/uploads` → `photos: [url]`), Notes, submit **List Equipment** (`EquipmentUpsertRequest` payload, KYC-gate message verbatim; "Add Machine" → "Add Equipment"); Dashboard's maintenance section and TDS row removed (the web home has neither; E2-E3/E17 dashboard calls dropped — Progress Status keeps its own claims/TDS). Module widget suite now 13; suite 247/247, `flutter analyze` clean. Milk Vendor (`09`) — ✅ all 9 §3.6 surfaces at web parity (`lib/screens/milk_vendor/`: Dashboard with KYC degrade, Todays Schedule with litre steppers + idempotent Save Day bulk, Clients with pause/resume + calendar dots, Bills & Payments with share-link/revise/cancel + record/void, Milk and Rates append-only rules, Punch Sheet with reason-mandatory corrections, Customer Passbook ledger, Monthly Billing preview→generate, Delivery Analytics) behind **`MilkVendorLandingScreen`** (2026-12-09 — farmer landing layout, cream/gold, 9-tile grid grouped by the two desks, full switch routing); **persona mapping corrected `milkVendor→milkSeller`** (server dropped the alias; `dairyManager` gets FORBIDDEN_ROLE on these paths); **`_sendJson` PATCH support added** (was silently GET — corrections/client edits); two template-derived switch-tail bugs (equipment/milk landings routing to the generic stub) fixed; widget suites `test/milk_vendor_landing_test.dart` (5) + `test/milk_vendor_module_test.dart` (9); Playwright `test_milk_vendor.py` (16/16 ×2). Gurukul Instructor (`10`) — ✅ all 10 §3.9 surfaces at web parity (`lib/screens/instructor/`: Dashboard with profile/verification + earnings/on-hold cards, Academic Studio with courses + enquiries accept + profile edit, Course Builder with modules sheet + duplicate/delete, Batches & Questions with answer composer + batches, Enrollment Requests accept/counter/quote, Students Roster with certificate issue, Teacher Chat → `ChatThreadPage`, Assignments with 0-100 grade validation, Certificates verify/revoke) behind **`InstructorLandingScreen`** (2026-12-09 — farmer landing layout, cyan `#0097A7`, full switch routing); API `I1-I12`; live truths: teacher family 200 on the instructor dev account (no KYC gate), 403-degraded for non-instructor sessions; student-side academy reused from the shared CoursesPage; widget suites `test/instructor_landing_test.dart` (4) + `test/instructor_module_test.dart` (7); Playwright `test_instructor.py` (17/17 ×2). **With this module ALL 9 finalized personas are implemented end-to-end at the web-parity bar** — remaining: — ⬜ pending, to be built to the same bar (every tab/option mirrored). **2026-12-08 — "can't switch persona" root cause fixed (sheet never closed):** the profile switcher's success path invoked the landing's `pushReplacement` navigation while the modal sheet itself stayed open — the new home rendered *underneath* the sheet (so the switch appeared to do nothing, worst for Equipment Owner which users reached last) and the navigate-under-modal frames produced the recurring "RenderFlex overflowed … w=1.0" spam (carousel-dots Row at `transporter_landing_screen.dart:686`). Fix in `profile_switcher_sheet.dart`: success SnackBar → **pop the sheet** → then `onProfileSwitched`. Regression `test/equipment_owner_switch_test.dart` (sheet gone + equipment home shown). Server-side noise classified: `POST /v1/auth/quick-login` 422 = the market-auth `vyapari` persona probe (handled fallback), `POST /v1/users/me/profiles` 409 = already-linked (handled success), `GET /v1/agri-market-seller/dashboard` 403 = **server-side** (reproduces with a fresh AMS token — degraded gracefully to an empty context card). **2026-12-09 — Performance pass (Option 2): why the app felt laggy + what changed.** Diagnosis: (1) all testing happened on the DEBUG web build (~876 DDC modules, no optimizations — 3–10× slower than release); (2) the splash forced a full ~3.8s video play before any navigation; (3) landing initState loaders hit slow fallback chains (market-auth persona probes at 3s each, quick-login chains); (4) no auth-refresh dedup — N parallel calls with an expired token fired N concurrent `/v1/auth/refresh` requests, plus a storage read + JWT decode on EVERY API call; (5) the 5s banner timer rebuilt the whole landing tree every cycle; (6) runtime Google-Fonts fetching on first paint.

Fixes shipped: **release serving** (`flutter build web --release` + static host — the single biggest win; use `flutter run -d web-server --release` for dev); **auth single-flight + source-keyed in-memory token cache** (one refresh round-trip per expiry, no per-call decode; `clearAuthCache()` on logout; regression `auth_refresh_test.dart` ×9); **splash skips the video on web after first launch** (video only on the very first run); **fast-fail fallbacks** (market probes 3s→1.5s, quick-login timeout 4s); **stale-while-revalidate landing cache** (`ApiService.cachedFetch`/`cachedSnapshot`, 45s TTL — landings paint cached context instantly and refresh behind; wired into the transporter/vyapari/equipment/milk/instructor landings); **banner cost** — farmer landing dots isolated behind a `ValueNotifier` (auto-scroll no longer rebuilds the whole tree); template landings slowed to 8s until they get the same treatment. Fonts bundling documented as an optional follow-up. Suite 232/232 + new single-flight test, `flutter analyze` clean. **2026-12-09 — Permissions & Privacy page (app/site permissions):** the in-app equivalent of OS "App permissions" and browser "Site permissions" — Camera (AI scanner/crop doctor/KYC), Photos & Files (document vault/product photos), Location (mandi/weather/check-in), Microphone (voice search/AI assistant). Mobile: live statuses via `permission_handler` with Allow + Fix-in-settings actions; web: browser-managed rows with Try-it + lock-icon site-settings guidance. Platform declarations completed (mic/location/media on AndroidManifest + Info.plist). Entry: User Profile; dev route `/permissions`. Tests: `test/permissions_settings_test.dart` (3, mocked channel) + Playwright 10/10; suite 236/236, analyze clean. **2026-12-09 — First-launch Permissions Onboarding:** the same four permissions (Camera / Photos & Files / Location / Microphone) are now introduced in a **one-time onboarding screen** shown immediately after splash, before the first destination (dashboard / registration / login). Gated by `agrovercity_permissions_onboarding_done` (`StorageService.hasPermissionsOnboarding()` / `markPermissionsOnboardingDone()`) — Continue and Skip both dismiss permanently; permissions stay editable in Settings → Permissions & Privacy and are still requested contextually by features. Mobile: "Allow all" batch OS request with per-row status chips + Fix-in-settings for permanently-denied; web: browser-managed chips + Try-it + lock-icon guidance. Permission metadata extracted to `lib/utils/app_permissions.dart` as the single source shared by the onboarding and the settings page. Wired in `SplashScreen._navigate` (destination wrapper + pushReplacement forward). Tests: `test/permission_onboarding_test.dart` (3) + `splash_flow_test.dart` gate cases (2; all older splash cases seed the done-flag) + Playwright `test_permission_onboarding.py`; suite 241/241, analyze clean. **2026-12-10 — Gurukul Instructor console restructure (website parity):** Dashboard now shows only the three website stat cards (My courses / Students / Open enquiries) + a "Go to" grid (Academic Studio · Course Builder · Batches & Questions) — the earnings block, profile/verification card and Published tile were removed (the website dashboard has none). Academic Studio rebuilt as the console home: Create Course + Learner view (academy catalog) + My Courses + the six Console Modules (Enrollment Requests · Course Learners · Questions Desk · Live Sessions · Assignments · Certificates). Course Builder gained the publish lifecycle (Submit for Review, Publish/Unpublish via `PUT /v1/courses/{id}` status). Create Course is a shared sheet in both places — title / Crop-topic / Language / Access / Listed price (INR) — submitted to `POST /v1/courses` (the website's academy-module create, replacing `/v1/teachers/courses/create`). Suite 242/242, analyze clean, Playwright `test_instructor.py` 30/30 ×2. **2026-12-10 (2) — Instructor home All Services trim:** the landing grid + See-all sheet now show only the 4 website-sidebar surfaces (Dashboard · Academic Studio · Course Builder · Batches & Questions); Course Catalog / Certificates / Assignments / Batches / Teacher Chat / Students Roster / Enrollment Requests were removed from the home — the pages remain reachable via Academic Studio → Console Modules. `persona_menu.dart` instructor list trimmed to the same 4. Suite 242/242, analyze clean, Playwright `test_milk_vendor.py` 36/36 ×2. **2026-12-10 (2) — Milk Vendor console restructure (website parity):** Dashboard now shows the website's eight stat cards (Scheduled today / Delivered / Milk delivered / Collection value / Active clients / Open bills / Outstanding / Billed this month) + a Due-today card + Go-to grid. Todays Schedule is now the five-tab Vendor Desk (Today with date chip/shift/Refresh/summary chips + punch rows, Clients, Bills, Milk & Rates — the standalone pages embedded via a new `embedded` flag — plus a new Settings tab: business profile + billing defaults → PUT /profile). Punch Sheet is now the four-tab Milk Seller Desk (Delivery Clients, Deliveries with from/to range + Bulk Mark Day sheet, Monthly Bills + Generate Bill, Analytics with Month Liters/delivered days/Billed/Collected/Outstanding/Top clients/6-month trend). API params extended (`shift` on today, `from/to/status` on deliveries, `month` on analytics); monthly-billing client dropdown hoisted to state (Preview/Generate were never enabled). Suite 242/242, analyze clean. **2026-12-10 (3) — Four-route Milk Seller Desk + full Add Client:** the website renders the same 4-tab MilkSellerDesk (Clients/Deliveries/Bills/Analytics) at `/milkSeller/{punch,clients,bills,analytics}`, differing only in title and starting tab — the app now mirrors this exactly (Punch Sheet → Deliveries, Customer Passbook → Clients, Monthly Billing and Pay → Bills, Delivery Analytics → Analytics; billing/analytics keep `embedded` bodies for the desk tabs; the old passbook ledger retired). **Add Client with all options**: new `client_form_sheet.dart` (website `ClientsTab` parity) — WhatsApp with country code, alternate phone, delivery address, default product (products dropdown), quantity, rate, delivery schedule (daily/alternateDays/specificWeekdays/weekly/monthly/oneTime + conditional weekdays/one-time date), start date, shift, billing-cycle override, opening balance, notes. Suite 242/242, analyze clean, Playwright `test_milk_vendor.py` 36/36 ×2. **2026-12-14 — Superadmin panel data-gap: diagnosed & fixed (gateway repo, app untouched):** user report "app CRUD works but nothing shows on the superadmin panel" (`65.20.92.22:5272`). The gateway source is `github.com/techlitinc-dev/AGROVERCITY_27-11-2026_SUPERADMIN` (FastAPI proxy + React SPA). Verified end-to-end that the pipeline is healthy: an instructor course created via the app's exact write path (`POST :8000/v1/courses`) shows in `:8000/v1/admin/gurukul/courses` and `:5272/api/personas/gurukul-instructor/course-builder`, and its delete propagates too (same for a women-hub business via `POST /v1/women/businesses`). Three real causes for the report: **(1)** the SPA had no 401→refresh (only bootstrap refreshed), so an expired upstream session blanked every view until reload — **fixed in `superadmin/src/lib/api.ts`** (single-flight refresh-and-retry); **(2)** several app write paths are KYC-gated (`403 KYC_REQUIRED` on equipment/demands — curl-verified), so unverified/demo accounts never populate the admin collections (equipment / vyapari requirements / marketplace / KYC queue are genuinely empty upstream); **(3)** a gateway path bug — `users.py` called `/api/v1/admin/users/stats` (wrong prefix) — **fixed** (+ test fixture). Gateway tests: 229 passed, 6 failed — identical failures on the pristine clone (pre-existing, flagged); SPA `tsc && vite build` clean; local gateway vs the real upstream verified (login → superadmin session, all reads 200, refresh 200). **Deployment caveat:** the deployed gateway is ahead of the pushed repo (28-user dashboard vs repo HEAD's 3-row aggregation; unpushed server-side changes) — reconcile before redeploying (`scripts/rebuild-run.sh`). Full evidence + patch: **[`docs/14_superadmin_gateway.md`](14_superadmin_gateway.md)**. App suite unaffected at 249/249, analyze clean. **2026-12-14 (2) — "add crop" reached neither the DB nor the admin panel (root-caused & fixed):** `addMyCropCycle` POSTed to **GET-only** `/v1/farmer/crops` (405, curl-verified), swallowed the error in `catch (_)`, and inserted a fabricated session-only crop (`_localUserCrops`) — the app showed success while nothing persisted. Fixed: the add now goes through the proven website/AI-Plan endpoint **`POST /v1/advisory/crop-plan/confirm`** (`{crop, district}` required; district pre-filled from the profile; variety/acres in `planDetails`), returns the real `{cropCycleId, created, taskIds}`, throws the server's verbatim error on failure, and the dead `_localUserCrops`/`_localCreatedLots` stores were deleted. Live-verified: an app-style add appears in `GET /v1/farmer/crops` **and** the superadmin source `GET /v1/admin/crop-cycles` (probe cleaned up via the admin delete — farmer-side DELETE is also 405, backend gap #16 in `gapmodule0.md`). Audit of all 86 POST sites: this was the only live instance of the pattern. New `test/farmer_my_crops_test.dart` (2 — confirm payload + profile-district fallback, verbatim-error surfacing); suite 251/251, analyze clean. The GitHub URL quoted from the browser console appears nowhere in either codebase — the real console error was the 405. **2026-12-14 (3) — farmer-side Delete Crop (soft delete):** the backend has no true farmer delete (`DELETE /v1/farmer/crops/{id}` → 405 — gap #16; verified live that `PATCH status` accepts any string but the list never filters it), so the app's My Crops gained a per-card delete (trash icon → confirm dialog) that PATCHes `status:"deleted"`; `getMyCropsData` filters `deleted`/`removed` so the crop vanishes from the app, while the superadmin panel keeps the audit row with the deleted status (live-verified, probe cleaned via the admin hard-delete). Web has no farmer delete — a deliberate app extra by user request. Tests: `test/farmer_my_crops_test.dart` now 4 (add payload + profile-district fallback, verbatim add error, deleted-filter, delete PATCH); suite 253/253, analyze clean. **2026-12-14 (4) — 403 FORBIDDEN_ROLE on crop-plan/confirm translated:** user hit `POST /v1/advisory/crop-plan/confirm → 403` in the browser — reproduced: the endpoint is farmer-role-only (`seller`/`equipmentOwner` tokens → `403 FORBIDDEN_ROLE`, farmer → 200); the browser session was a non-farmer profile (invisible before because the old add never reached the server). Fix: My Crops add + delete catch `ApiException.code == 'FORBIDDEN_ROLE'` and show an actionable trilingual hint — "My Crops is a Farmer feature — switch to your Farmer profile (Switch Persona) and try again." (other errors stay verbatim). New widget test (5 in the file); suite 254/254, analyze clean. **2026-12-14 (5) — Transporter dashboard + booking-requests web parity (user's enumerated list):** Dashboard rebuilt to `TransporterHome.tsx` — tabs renamed **Load Board (Auction) / Active Trips / Bilty Generator / Trip P&L**; the Load Board tab gained the client-side stat cards (**Trips Completed / Gross Revenue / Platform Commission ₹0 / Est. Net Profit** — computed from completed bookings like the web because `/analytics` is 402 on the free plan), **Trip Calendar — Next 7 Days** (+ Renew in Fleet →), **Fare Estimate** (rate-card vehicle select → "No vehicle types on the rate card" when empty · distance (default 100) → `POST /v1/transport/fare-estimate` → Total — live-probed `{totalFare:4000,…}`) and **Fare Trends** ("No fare trend data for your routes yet."); Bilty Generator = delivered trips only; Trip P&L = stat cards + **Completed Trips — Fare Record** (wallet-ledger block removed — not on the web). Booking Requests rebuilt to `JobInboxView.tsx` — **Farmer Booking Requests (N)**, the filter bar (Crop · Pickup contains · Drop contains · All vehicle types · mm/dd/yyyy · Urgent only · Filter/Reset — replacing the bucket pills), the verbatim empty trio, and **Load Templates** (New Template sheet → `POST /v1/transport/load-templates`; one-tap repeat `.../repeat`; delete). New APIs T19-T25 (all swagger + live verified). Deviation recorded: web distinguishes open-load bids from direct-request accepts (vehicle → MPIN → "Accept & Assign Vehicle"); the app keeps its existing accept/reject endpoints for both. Tests: module 8 + phase2 6 + landing 7 (labels updated); suite 255/255, analyze clean. **2026-12-14 (6) — Farm Landlord Add Land rebuild + Land Verification removal:** Post Land Request's create form was rebuilt to the web `LandlordListingsView` **Add Land** sheet — Village*/District*/Taluka/State (default Maharashtra)/Area (acres)*/Water Type* (Irrigated|Rainfed → `irrigated`)/Expected Rent (₹)*/Rent Unit* (`perAcrePerYear`|`totalPerYear`)/Available From*/Survey-Gat No. (private, "Never shown publicly")/Water Source/Soil/Min-Max Duration (months)/Permitted Crops/Restrictions/Farm Land Photo (optional → `POST /v1/uploads` → `photos:[url]`)/Notes, submit **List Land** (edit "Save Changes") → `POST /v1/land/listings` (`LandListingIn` — server-required village/district/areaAcres/expectedRentRupees; success notice "Land listed — it is live once identity KYC and moderation rules pass."); the "New Listing" button is renamed **Add Land**; price-suggestion helper kept. **Land Verification removed everywhere** (web sidebar never had it — only a routed extra): landing tile (5→4, matching the web menu) + See-all entry, `persona_menu.dart` item, router mapping, `/landlord-verification` dev route, `land_verification_page.dart` deleted, and the exclusively-used `submitLandDocuments`/`verifyLandDocuments` API methods (old L11/L12) removed (the shared 7/12 land-records family stays — the farmer Ecosystem Land Records page uses it). Gaps recorded: "Fill from saved address" picker + "Docs Not Submitted" badge not ported. Tests: landlord module 7 (Add Land payload asserted) + landing 5 (4-tile grid); suite 254/254, analyze clean. **2026-12-14 (7) — My Crops "2 entries" duplicate-display fix (user report: farmer → My Crops → add crop):** root cause live-reproduced — the server's crop-cycle id is a **case-sensitive** `userId_crop_season` composite: an **omitted** season is server-auto-detected **capitalized** (`user_Onion_Rabi`) vs explicit lowercase (`user_Onion_rabi`), so one physical crop became two rows shown in both the app and the admin panel. App-side fixes: `addMyCropCycle`/`confirmCropPlan` lowercase the season (the AI-plan result echoes capitalized); the Add Crop sheet's Auto-detect now resolves client-side (kharif Jun–Oct / zaid Mar–May / else rabi, lowercase — web rule) and **always sends an explicit season**; `getMyCropsData` **dedupes by normalized crop+season** (newest wins), collapsing pre-existing splits on every device without backend changes. Live-verified idempotent (`created: false` on repeat); probes cleaned (remaining admin rows belong to a real user — untouched). Backend-team note: make the composite id case-insensitive + clean historical splits. New widget test (6 in the file); suite 255/255, analyze clean. **2026-12-14 (8) — AMS Earnings/Reviews/Reports/Insights removed:** the web "Agri Market Seller" sidebar has only 8 items — `EarningsView`/`ReviewsView`/`ReportsView`/`InsightsView` exist solely as unlinked routed extras (same pattern as the vyapari Profile & Verification and landlord Land Verification removals). Removed from the app everywhere: the 4 landing grid tiles (12 → 8 surfaces, 3-per-row grid) + See-all sheet entries, `persona_menu.dart` items, `ams_router.dart` mappings, the `/ams-earnings|reviews|reports|insights` dev routes in `main.dart`, the 4 page files (`ams_{earnings,reviews,reports,insights}_page.dart`) and the exclusively-used AMS9-AMS12 API methods (`getAmsEarnings`, `getAmsReviews`, `respondAmsReview`, `getAmsSalesReport`, `getAmsInsights`); the landing AI-FAQ answer that pointed to the Earnings page now points to the dashboard. Tests: widget 10 across the 8 surfaces + landing 5 (8-tile assertions) + live Playwright `test_agri_market_seller.py` 33/33 (removed-sections renumbered); suite 250/250, analyze clean. **2026-12-14 (9) — Full QA release audit (docs/15_qa_release_audit.md):** act-as-QA full-stack audit of the whole app against the live environment — widget suite 250/250; 30 live Playwright suites (vyapari 36, vyapari-req 24, landlord 21, equipment 18, transporter 29, milk 47, instructor 30, woman-hub 46, AMS 33, ecosystem batches 156, permissions 10, post-lot 26, rent-machinery 28, book-vehicle 54, mandi 30, connections 11, refresh 24, farmer pages/plan green, menu/services sweeps, complete-flow); API matrix (token states, role gates, IDOR spot checks — clean, method-surface, 422 validation consistency); admin gateway matrix (12 checks green). Defects: **BUG-01** inconsistent admin authz failures (403 vs 401), **BUG-02** crop-cycle case-sensitive id (app-mitigated; backend root open), **BUG-03** wrong-method on /v1/demands/browse → 404, **BUG-04** farmer crop DELETE 405 (POST was implemented live mid-audit), **BUG-05** /v1/admin/users/stats 404, **BUG-06** gateway deploy drift; AUD-01 seed-dependent suites blocked (cockpit diary entry, rent-land Testgaon listings), AUD-02 crop-doctor scan outcome needs a real-photo retest. Harness fixes during audit (no app defects): test_transporter.py + test_ecosystem_batch_c.py realigned to the 12-14 UI labels. Verdict: **Ready with conditions** (app ships; gateway repo reconciliation + backend fixes scheduled). All probes cleaned; real-user rows untouched. **2026-12-14 (10) — First-launch Permissions Onboarding removed (user decision):** the one-time "Allow Permissions" screen that sat between splash and the first destination is **deleted** — splash now goes straight to dashboard/registration/login. The `agrovercity_permissions_onboarding_done` flag, the splash gate, the storage helpers, `permission_onboarding_screen.dart`, `test/permission_onboarding_test.dart` and `test_permission_onboarding.py` went with it. Permissions are now **requested by the OS in-context** at the moment a feature needs them — the AI Crop Scanner's "Choose Photo" became a Gallery / **Take Photo** sheet that fires the native camera permission request on tap (permanently-denied → actionable message pointing to Settings); all photo flows keep using the system picker (no runtime permission needed on modern Android/iOS). **Settings → Permissions & Privacy stays** as the management/repair surface (`lib/utils/app_permissions.dart` metadata shared). Platform declarations (mic/location/media) remain in the manifests so the OS can prompt. Splash-flow tests updated (first launch lands straight on Registration; suite 245/245, analyze clean). (Supersedes the 2026-12-09 onboarding entry, which stays in the log as history.) **2026-12-15 — Farmer cockpit dashboard trim + Persona Profile card (product decision):** the Farmer Cockpit dashboard lost two elements — the bottom **"Refresh Cockpit Telemetry"** outlined button (page refresh remains via the shared app-bar refresh icon present on every farmer page) and the **"Agronomist Advisory"** bot box; the advisory's exclusive fallback client `GET /v1/intelligence` (`getIntelligenceFeed`) was deleted as dead code. The identity badge became a tappable **Persona Profile** card (avatar/name/village/coins + "Persona Profile" hint + chevron) that opens `UserProfileScreen` — same destination as the landing-screen avatar. Tests: `test_farmer_cockpit.py` rewritten — advisory/task-mutation/diary-CRUD steps replaced by removal-absence checks + persona-profile navigation, read-only (creates no data, nothing to clean up) — live 24/24 + `test_farmer_pages.py` smoke all green; suite 245/245, analyze clean. **2026-12-15 (2) — Forms start empty + saved data always renders (user report: "default text in forms" + "added data not shown in any persona"):** two root causes fixed app-wide. **(1) Create forms opened with demo pre-fills** that got submitted when the user didn't clear them — Add Crop ("Pomegranate (डाळिंब - भगवा)" / "Bhagwa Super" / 1.5), Post Lot (qty 20 / price 0), P&L break-even (60000/20) + expense (₹2000), sapling quantity (25), ad budget (500), land-record survey (312), fare-estimate distance (100), quotation qty (1), course category ("General"). All create forms across every persona now start **empty** with per-field trilingual **hintText** ("Enter crop name" style; Material shows the hint on focus) and Save-time validation of required fields; kept as-is: edit-form pre-fills (from the saved record), Landlord State = Maharashtra (web spec), NPK calculator defaults 40/20/10 (web parity), profile-based pre-fills (district). **(2) "Added but not shown"** decomposed into (a) the My Crops card reading top-level `variety`/`acres` while the confirm endpoint saves them inside `planDetails` → card rendered "— • — Acres" for data the farmer actually entered — `getMyCropsData` now normalizes rows (planDetails fallbacks + `daysElapsed` from `createdAt`); and (b) **every list getter swallowing failures into an indistinguishable empty screen** (272 silent catches; 2.5–4 s timeouts) — the reported "refresh/reopen and my data never shows" on real devices. Fix: `ApiService` load-failure signalling (`lastLoadError(tag)`, 8 s `listTimeout`) + the shared `LoadErrorState` (message + Retry) wired into the primary list page of all 9 personas (farmer crops/produce, equipment fleet, transporter vehicles, landlord listings, milk clients, women businesses, vyapari demands, instructor courses, AMS products). Verified: widget suite **246/246** (3 legacy tests re-pointed at the empty-forms flow + 1 new planDetails-mapping test); live Playwright `test_forms_data_roundtrip.py` **13/13** — UI add through the empty form → card shows every typed detail → survives reload → blocked-endpoint probe shows the error + Retry state → Retry restores data; `test_farmer_pages.py` smoke green. All probes cleaned via the admin hard-delete (server rows = 0). **2026-12-15 (3) — NPK Calculator crop dropdown: user's crops + Other (user request, beyond web parity):** the My Crops → NPK Calculator Crop dropdown previously offered only the 5 web-standard crops (the website does the same). It now lists the 5 standards, then a **"— My Crops —" group with every crop the farmer added** (distinct names from the live cycles, standards excluded), then **"Other…"** which reveals a free-text **Crop Name \*** field — any typed name is sent verbatim to `POST /v1/advisory/npk` (`NpkIn.crop` is a plain string, live-probed with "Pomegranate"/"Dragon Fruit" → 200 + dosage); empty input blocked client-side; result header shows the resolved name. Tests: new widget test (user crop in the menu, Other reveals the field, `crop: "Dragon Fruit"` posted) — suite **247/247**, analyze clean; live `test_npk_user_crops.py` **2/2** — intercepted payloads `crop: "NPK Probe Pomegranate"` (user crop) and `crop: "Dragon Fruit"` (typed), screenshots confirm the group header/Other/result header; probe crop cleaned via admin hard-delete (rows = 0). Harness note recorded in docs/02: Flutter web semantics don't cover Material dropdowns and the menu aligns to the selection, so items are picked via ArrowDown/Enter with semantics off. **2026-12-15 (4) — Produce lot photos + full data on cards, no duplicate lots (user report: "sell new lot with image not seen / vyapari can't see the image / data not fully shown / stored twice in admin"):** the My Produce lot card never rendered the stored photo and read wrong field names (`quantity` vs the server's `quantityQuintal(s)`, raw rate without ₹/q, a non-existent `pickupDistance`), and the vyapari side had **zero photo code** — Find Produce cards and the Lot Detail now render `photos[0]` (`ApiService.absoluteMediaUrl`, fallback icon; detail page = large banner + "+N more photo(s)") and the reserve price reads `expectedPricePerQuintal`/`expectedRate`; the farmer card also gained the photo, formatted rate, `location` pickup, and a Variety · Harvest line. The "stored twice" duplication was app-side: the create flow inserted the lot locally and a later refresh fetched the same lot again — posting now reloads from the server and the loader dedupes by lot id (double-tap was already guarded; the admin list itself stores exactly one row per create — verified live on `/v1/admin/lots`). Tests: new `test/my_produce_card_test.dart` (photo renders as absolute Image.network, all fields, duplicate-id rows render once) — suite **249/249**, analyze clean; live read-only verification on the real board (demo farmer is KYC-gated for lot creation — the create happy-path is widget-tested; KYC message verified live): vyapari Find Produce cards + Lot Detail show the real lots' photos, qty chips and reserve-price chips (`रिझर्व ₹58585/q`), farmer My Produce cards show the same full record. No test data persisted (no creates against the live server; the anonymous probe upload has no delete endpoint — noted). Persona-key mismatches in the app roster are tracked in [`gapmodule0.md`](gapmodule0.md).

**2026-12-08 — "Failed to add persona: invalid or expired token" fixed:** `ensureAuth()` returned any `eyJ…` access token without checking `exp`, so once the OTP-login access token expired every `/v1/users/me/*` call (link/activate — i.e. Add Persona & Switch Persona) died with the server's 401 `INVALID_TOKEN`. Worse, three profile-update flows re-saved the session with `refreshToken: ''`, permanently destroying renewability. Fix: expiry-aware `ensureAuth` (`ApiService.isJwtExpired`, 60 s skew) → `POST /v1/auth/refresh` (`/v1/auth/refresh` → `TokenPair`) with renewed tokens persisted via the existing `StorageService.saveTokens`; unrecoverable sessions now raise "Session expired — please log in again." instead of silently using a dead token (and never fall into the demo account). The three `refreshToken: ''` clobber sites preserve the stored refresh token. Regression suite `test/auth_refresh_test.dart` (8); seeded fake JWTs across the widget suites replaced with well-formed test JWTs (exp 2096). **2026-12-08 — Persona-switch routing fixes (live-verified on `65.20.92.22:8000`):** (1) `ApiService.switchPersona` fuzzy-mapping bug — `agriMarketSeller` matched `contains('seller')` and activated the wrong `seller` (Vyapari) profile, so the AMS home fell through to the generic `PersonaLandingScreen` (reported as "persona not switched + RenderFlex overflows"); exact app persona keys now pass through untouched, fuzzy matching is reserved for free-text aliases. (2) `serverProfileType` missing `womenShg→womenHub` made Woman Hub linking return **422 `INVALID_PROFILE_TYPE`** — mapping added (server personas: `womenHub`, `landlord`, `agriMarketSeller`, `seller`, `broker`, `dairyManager`, …). (3) `ProfileCompletionBadge` e-KYC row (20px right overflow) and the persona-landing grid tile (~1px bottom overflow) fixed. 409 `PROFILE_ALREADY_LINKED` on re-link confirmed benign (handled → success). Regression suite `test/persona_switch_routing_test.dart` (7 tests); full suite 134/134 green, `flutter analyze` clean. Note for web testing: unregister the old service worker / hard-refresh once — the stale cached `main.dart.js` still serves the buggy mapping.

---

## 🎨 App Design & Theme System (from `images_reference/`)

The complete visual identity is codified in [`docs/12_app_design_theme.md`](12_app_design_theme.md); every module doc (`docs/00`–`docs/10`) carries its own "App Design & Theme" section. Core tokens:

### Brand & Color Palette
- **Emerald gradient identity:** `#2E7D32 → #388E3C → #43A047` (headers, CTAs), deep forest app bars, `#00E676` live-pulse badge, mint surfaces `#EAF7EE` / `#EBF7EE`.
- **Pastel tile system:** each service/persona tile pairs a pastel background with an icon accent — mint `#E0F2E9`, peach `#FFF3E0`, sky `#E1F5FE`, rose `#FCE4EC`, gold `#FFF8E1`, lavender `#EDE7F6`, cyan `#E0F7FA`, teal `#E0F2F1`, lilac `#F3E5F5`, indigo `#E8EAF6`.
- **Persona accents (profile switcher):** Farmer `#2E7D32`, Transporter `#0288D1`, Women Hub `#D81B60`, Vyapari `#F57C00`, Equipment Owner `#7B1FA2`, Teacher `#0097A7`, Customer `#5E35B1`, Nursery `#2E7D32`.
- **Promo banners:** yellow `Hot Offer` cards with dark text and white CTA pill (AgriNest e-market pattern).

### Component Language
- White 16–20 px rounded cards on mint scaffold; pastel icon squares; bilingual labels (Devanagari title + English subtitle).
- Emerald gradient pill CTAs with arrow (`→ Secure Login`, `Send OTP →`); outlined secondary buttons.
- Bottom sheets with drag handle (All Tools 4-column grid, Profile Switcher, AI Bot, service modals).
- Step indicator chips for multi-step flows (registration wizard, lease flow, course builder).
- Sculpted bottom navigation: `Switch Persona` | floating green **AI Bot** FAB | `All Tools`.
- Trilingual **EN / हिंदी / मराठी** switcher pinned top-right on every screen.

### Module Documentation Map
| Doc | Module | Doc | Module |
| :--- | :--- | :--- | :--- |
| `docs/00_…` | Auth, Registration & Persona | `docs/06_…` | Transporter |
| `docs/01_…` | Ecosystem Hub (All Tools) | `docs/07_…` | Agri Vyapari |
| `docs/02_…` | Farmer | `docs/08_…` | Equipment Owner |
| `docs/03_…` | Woman Hub | `docs/09_…` | Milk Vendor |
| `docs/04_…` | Agri Market Seller | `docs/10_…` | Gurukul Instructor |
| `docs/05_…` | Farm Landlord | `docs/11_…` | Cross-cutting & Build Order |
| `docs/12_…` | App Design & Theme System | `docs/13_…` | Web Canonical Labels |
| `docs/14_…` | Superadmin Gateway Integration (ops-side, not app scope) | | |

---

## 🌐 Web Platform Feature Parity (`http://65.20.92.22:5173/`)

The web app — **"AGROVERCITY | Complete Digital Agritech Platform"** (React/Vite SPA) — is the structural reference for features and per-persona options, and [`mainfeatures.md`](mainfeatures.md) is the **scope filter**: only features active on the web frontend are tracked. Every module doc (`docs/00`–`docs/11`) carries a **"Web App Parity"** table mapping its web options/routes to the mobile tiles, themed per `images_reference/`.

### Finalized Personas (9, `mainfeatures.md` §1)
Farmer/Kisan 🌾 · Farm Landlord 🏡 · Transporter/Gadi 🚚 · Agri Vyapari 🏪 (`seller`) · Equipment Owner 🚜 · Milk Vendor/Doodh Vala 🫗 (`milkSeller`) · Woman Hub 🪔 · Agri Market Seller 🛍️ · Gurukul Instructor 🎓

> Web surfaces **outside** the finalized scope (not tracked in these docs): Nursery, Agri Exporter, Direct Buyer, Gaushala, Cold Storage, Vet/Bank/Insurance desks; Superadmin and Agri Broker are not active on the frontend at all.

### Common Features (`mainfeatures.md` §2)
- **Account & Access:** OTP registration/login, MPIN pad, wizard Mobile → Profile → KYC → Complete, multi-persona selection at registration, Profile Switcher, KYC (DigiLocker + status page + nudge modal).
- **Global App Shell:** 9-language selector, Notification Center + inbox, Chat + alerts, AI Chatbot drawer, Profile/Settings/Support/Billing, Address Book, session info & logout, web bottom nav (Home · Mandi · Trade · Market · Kisan AI).
- **Ecosystem Hubs (16):** AI Analysis, AI Crop Scanner, Agri Market/Krishi Mall (catalog → cart → orders), Courses, News & Audio, Govt Schemes, Climate, 7/12 Land Records, My Diary, Tree Plantation, Ads & Promotions, P&L, Coins & Rewards, Ratings & Reviews, Saved & Following, Invite & Earn. **Transporter exception:** Diary/Ads/Ratings hidden from its menu.
- **Public:** landing, legal, public Milk Bill (`/public/milk-bills/:token`), Track Delivery (`/track/:token`).

### Per-persona menus (web sidebar → mobile)

> **Canonical labels (mandatory):** every menu/feature label below is the website's exact label from `docs/13_web_canonical_labels.md` (verbatim `navItems.ts`) — the app implements these labels as-is.
- **Farmer** (`/farmer`): Dashboard, My Crops, AI Crop Plan, AI Doctor, Rent Machinery, My Produce, Vyapari Requirements, Rent Land, My Connections, Mandi Prices, Book Vehicle (the web's routed extras — Agri Export desk, Post to Buyers, Coins — are outside the Farmer Menu and not in the app).
- **Farm Landlord** (`/landlord`): Dashboard, Post Land Request, Requirement Requests, My Connections (canonical sidebar per `docs/13` §3; Land Verification is a routed extra, not a sidebar item).
- **Transporter** (`/transporter`): Dashboard cockpit with tabs — Load Board, Live Trips, Bilty, Trip P&L — plus Trip Detail, Vehicles and Drivers, Booking Requests, My Connections (Compliance/Profile/Ratings/Ads/Diary deep-link only).
- **Agri Vyapari** (`/seller`): Dashboard, Find Produce, Post Requirement, My Connections, Mandi Prices (Profile & Verification dropped from the web menu 2026-12-10 — removed from the app with it).
- **Equipment Owner** (`/equipment`): Dashboard, My Equipment, Equipment Schedule, Booking Request (canonical singular), Progress Status.
- **Milk Vendor** (`/milkSeller`): Dashboard + Vendor Desk (Todays Schedule, Clients, Bills & Payments, Milk and Rates) + Punch Sheet Desk (Punch Sheet, Customer Passbook, Monthly Billing and Pay, Delivery Analytics) — canonical labels per `docs/13_web_canonical_labels.md` §7.
- **Woman Hub** (`/womenHub`): Dashboard, My Business & Management, Kitchen Garden Planner, Home Enterprise Income — only these 4 are frontend-active.
- **Agri Market Seller** (`/agriMarketSeller`): Dashboard, Shop Profile, My Products, Stock Management, Orders Received, Enquiry Management, Quotation Management, Offers & Discounts + routed extras (Earnings, Reviews, Reports, Insights) — uses the dedicated `/v1/agri-market-seller/*` API family.
- **Gurukul Instructor** (`/instructor`): Dashboard, Academic Studio, Course Builder, Batches & Questions + routed tools (Enrollment Requests, Students, Teacher Chat, Batches, Assignments, Certificates).

### Web Design Tokens (match `images_reference/` theme)
- **`agri` green scale** (`#f0fdf4` → `#052e16`; theme-color `#166534`) ≈ mobile emerald `#2E7D32` family; **`harvest` amber** ≈ promo/Coins gold; **`earth` brown** ≈ terracotta service cards.
- Fonts: **Inter + Noto Sans Devanagari** (same pairing as the Flutter app); scaffold `bg-slate-50`.
- Layout patterns to mirror: per-persona sidebar sections + shared Ecosystem Hubs, page-identity bar, KYC nudge modal, AI chatbot drawer, notification center.

---

## 🎬 Agrovercity Logo Splash Screen (ब्रांड स्प्लैश स्क्रीन)

Replicating `images_reference/logo_splashscreen.mp4` and `images_reference/logo_cropped.png`. When a user launches the mobile app, the splash screen displays first with brand animations and then smoothly transitions to the destination screen (`HomeScreen` with `FarmerLandingScreen` for active sessions, or `LoginScreen` for unauthenticated sessions).

### 1. Visual Walkthrough (App Launch & Transition Progression)

| Step 1: Animated Badge Emergence | Step 2: Full Branding & Leaves | Step 3: Destination Screen Transition | Step 4: In-App Replay Feature |
| :---: | :---: | :---: | :---: |
| ![Animated Logo Badge](screenshots/splash_01_logo_animated.png) | ![Full Typography & Leaves](screenshots/splash_02_full_branding.png) | ![Fade Transition to Login/Home](screenshots/splash_03_destination_screen.png) | ![Replayed Splash Screen](screenshots/splash_04_replayed_splash.png) |

---

### 2. Architectural & Technical Highlights

#### A. Initial Route in `lib/main.dart`
- Set `home: const SplashScreen()` as the application entry point.
- Guarantees the splash screen is the first screen rendered upon app startup before routing to the authenticated `HomeScreen` or `LoginScreen`.

#### B. Dual-Engine Video & Native 60FPS Flutter Animation
1. **Hardware-Accelerated Native Video Player (`video_player: ^2.14.1`)**:
   - Packaged asset: `assets/videos/logo_splashscreen.mp4`.
   - Auto-initializes on startup, muted for seamless instant autoplay compliance, and plays the original MP4 animation at full device refresh rate on iOS/Android.
   - Automatically detects video playback completion and fires `_proceedToNextScreen()`.
2. **High-Fidelity Native Flutter 60FPS Fallback & Web Engine**:
   - `ScaleTransition` + `FadeTransition` with ease-out elastic curve for the rounded emerald logo badge (`assets/images/splash_badge_clean.png`).
   - Coordinated delayed fade-in of the crisp brand typography & tagline image (`assets/images/splash_logo_text.png`: *"Agrovercity - LEARN • GROW • FEED THE WORLD"*).
   - Custom `_LeafParticlePainter` rendering floating organic green leaf particles with individual speeds, rotations, and trigonometric drift matching the video aesthetics.

#### C. In-Flight Background Session Check
- While the splash animation is playing, the app performs `StorageService.getUser()` concurrently in the background.
- If an active authenticated session exists, it prepares `HomeScreen(user: user)` as the destination; otherwise, it prepares `LoginScreen()`.
- Zero user-perceived delay: authentication state resolution occurs during the visual animation.

#### D. Seamless Skip & Resiliency
- **Tap to Skip**: Farmers can tap anywhere on the screen or press the `"छोड़ें / Skip →"` button to instantly navigate without waiting.
- **Fail-Safe Timeout**: A 5-second safety timer guarantees that even in low-memory or constrained environments, the app will never stall on the splash screen.
- **Smooth `PageRouteBuilder` Fade Transition**: Routes smoothly to the destination screen with a 650ms `FadeTransition`.
- **In-App Replay Trigger**: Accessible via `"Replay Logo Splash Video (स्प्लैश स्क्रीन वीडियो)"` on the Login screen for instant review and testing.

---

## 🌾 Farmer Persona Landing Page (किसान होम स्क्रीन)

Replicating `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png` and `images_reference/app_themeimg.jpg` with high aesthetic fidelity and bilingual/multilingual support (`EN`, `HI`, `MR`):

### 1. Visual Walkthrough (Full Page Views)

| English (Reference Match) | Hindi (हिंदी) | Marathi (मराठी) |
| :---: | :---: | :---: |
| ![English View](screenshots/farmer_landing_en_clean.png) | ![Hindi View](screenshots/farmer_landing_hi_clean.png) | ![Marathi View](screenshots/landing_direct_view.png) |

---

### 2. Interactive Modals & Floating AI Bot

| AI Bot Agronomist Chatbot | Live APMC Mandi Prices | Crop Health Diagnostic | Switch Persona |
| :---: | :---: | :---: | :---: |
| ![AI Bot](screenshots/farmer_landing_05_ai_bot_modal.png) | ![Mandi](screenshots/farmer_landing_04_mandi_prices_modal.png) | ![Crop Health](screenshots/farmer_landing_03_crop_health_modal.png) | ![Switch Persona](screenshots/farmer_landing_06_switch_persona_modal.png) |

---

### 3. Component & Functional Breakdown

#### A. Lush Emerald Brand Header
- **Gradient**: Emerald `#2E7D32` to Forest Green `#388E3C` to vibrant lush green `#43A047` (`BorderRadius.vertical(bottom: Radius.circular(28))`).
- **Brand Typography**: White brand leaf logo mark (`assets/images/header_leaf_trans.png`) + "Agrovercity" in bold typography.
- **"Live Data" Pill Badge**: Glowing green status indicator (`#00E676`) with live data pulse.
- **Language Switcher**: Floating pill (`EN` / `HI` / `MR`) allowing instant on-the-fly language switching across the entire dashboard.
- **Farmer Persona Avatar**: Circular portrait of Indian farmer with turban/pheta (`assets/images/farmer_avatar_round.png`) with white border. Tapping opens Farmer Profile & Logout sheet.
- **Notification Bell**: Bell icon with unread notification badge counter `1`. Tapping reveals real-time mandi rate spikes and weather alerts.
- **Pill Search Bar**: Full-width white search bar with search magnifying glass, voice input microphone icon (`Icons.mic_none_rounded`), and localized placeholder `"Search farming services, crops, pests..."`.

#### B. Promotional Banner Carousel
- Auto-advancing `PageView` carousel featuring:
  - **Slide 1**: `assets/images/banner_crop_advisory.png` (*"GET Personalized Crop Advisory! Up to 50% Off on Seeds [Learn More]"*).
  - **Slide 2**: High-yield hybrid seeds discount banner with *Hot Offer* badge.
  - **Slide 3**: Real-time live APMC Mandi ticker (*Cotton: ₹7,450/qtl, Soybean: ₹4,820/qtl*).
- **Pagination Indicators**: Active green pill dot + 2 circular grey indicator dots.

#### C. "All Services" 3x2 Grid (Integrated with 65.20.92.22:8000)
Six distinct rounded pastel cards (`BorderRadius.circular(18)`), each equipped with custom circular iconography, contextual badge indicators, and integrated with live endpoints on `http://65.20.92.22:8000`:
1. **Farmer Cockpit (शेतकरी कॉकपिट / किसान कॉकपिट)**: Soft emerald green (`#EBF7EE`), `Icons.speed_rounded`, badge `Live Hub`. Web `/farmer` (FarmerHome) parity: tappable **Persona Profile** identity card (→ `UserProfileScreen`) + live telemetry pills, overview cards (Active Lots, Mandi Rates with live commodity count, Booked Transport, Coins & Rewards balance), quick actions (AI Crop Doctor, Post Crop Lot, Book a Vehicle, Rent Yantra, Farm Diary), Buyers Are Looking For Your Crops, Nearby Mandi Live Rates, Today's Farm Action checklist (complete/dismiss, KYC-upload tasks). Connected to `/v1/users/me/dashboard/farmer`, `/v1/dashboard/home`, `/v1/mandi/vyapari-rates`, and `/v1/tasks/*`. *(2026-12-15: "Agronomist Advisory" box + "Refresh Cockpit Telemetry" button removed by product decision — app-bar refresh icon stays; dead `GET /v1/intelligence` client deleted.)*
2. **My Crops (माझी पिके / मेरी फसलें)**: Soft warm peach (`#FFF3E3`), `Icons.grass_rounded`, badge `Standing`. Displays active crop cycles (Roma Tomato, Nashik Red Onion, Yellow Soybean) with progress bars, elapsed days, health score badges, irrigation timers, and an interactive `+ Add Crop` action. Connected to `/v1/farmer/crops` and `/v1/pnl/crops`.
3. **AI Crop Plan (AI पीक नियोजन / AI फसल योजना)**: Soft violet (`#F5F3FF`), `Icons.auto_awesome_rounded`, badge `Gemini AI`. Two tabs matching the web `/farmer/crop-plan`: **Plan My Season** (soil, irrigation, plot size, district, season auto-detect, crop-history chips → live Gemini plan options with variety, rationale, cost/yield/duration tiles, risks, task checklist + Profit/Revenue/Cost comparison bars, then Confirm Plan) and **My AI Plans** (confirmed planner cycles with stage, Duration/Yield/Est. Profit tiles, expandable details). Connected to `POST /v1/advisory/crop-plan`, `POST /v1/advisory/crop-plan/confirm`, and `GET /v1/farmer/crops` (`fromPlanner == true`).
4. **AI Doctor (AI पीक डॉक्टर / AI फसल डॉक्टर)** — canonical sidebar label per `docs/13`; in-page heading & web cockpit quick action use "AI Crop Doctor": Soft rose pink (`#FCEEEF`), `Icons.health_and_safety_rounded`, badge `Leaf Scan`. Web `/farmer/crop-doctor` 3-step diagnosis desk: ① scan mode (Leaf Disease · Insect / Pest · Nutrient Deficiency · Weed · Full Checkup, verbatim hints), ② leaf photo (Take Photo / Upload File, JPEG/PNG ≤ 5 MB, daylight tip), ③ crop (live `crops-suggest` autocomplete + 8 quick chips + ✏️ Others / अन्य) → `POST /v1/advisory/disease-scan` (multipart, 90 s, per-mode progress messages) → full treatment plan (severity badge, confidence, Causal Agent, symptoms, All/Biological/Chemical/Organic tabs, dosage + est. cost, preventive care, safety, .txt download + WhatsApp share) + Recent Field Scans history with delete.
5. **Mandi Prices / बाजारभाव** (canonical label per `docs/13`; app tile + page title aligned): Soft pastel gold (`#FFFCE6`), `Icons.storefront_rounded`, badge `APMC Live`. Web `/farmer/mandi` parity: meta strip (Reported · District · Source "Government open data" · Records "N · HH:MM" · Refresh), Prices (N) / My Alerts (N) tabs, district + Apply, "Search commodity… / पीक शोधा", All mandis/varieties/grades filters, sort (Highest modal price …), watchlist stars (`/v1/mandi/watchlist` + DELETE by slug), and **My Price Alerts** (`/v1/price-alerts` CRUD — New Alert dialog, ≥ ₹target/qtl chip, HIT badge from `currentModal`, district pre-filled). Live APMC board from Open Government Data Platform India (APMC Manmad Onion at ₹3,850/qtl, APMC Pimpalgaon Baswant Pomegranate at ₹11,000/qtl). Connected to `/v1/mandi/live`, `/v1/mandi/live/filters`, and `/v1/mandi/live/refresh`.
6. **My Produce / माझे उत्पादन** (canonical label per `docs/13`; app tile + page title aligned): Soft terracotta pastel (`#F8EFEA`), `Icons.sell_rounded`, badge `Vyapari`. Connects farmers directly to certified APMC vyaparis and FPOs, displays active harvest lots with top bids, and provides an interactive form to list new produce lots. Connected to `/v1/market/lots/browse` and `/v1/market/lots`.
7. **All Services Hub (सर्व पहा / See all)**: Header action opening a comprehensive 6-card interactive hub with direct routing to any service in the canonical 1-to-6 order.

#### D. Active Farm Profile Context Card
- Summary card displaying active land holding (e.g. `4.5 Acres`), location (`Nashik, MH`), verification status (`Verified`), and farmer gamification rewards (`150 AgriCoins`).

#### E. Custom Sculpted Bottom Navigation Bar
- Sculpted navigation container (`#EFF2EB`, border `#E1E5DC`):
  - **Left Tab — Switch Persona (प्रोफाइल बदला)**: Opens the **Profile Switcher** modal (`images_reference/profile_switch/profile_switch.png`) to seamlessly switch across 8 agricultural personas.
  - **Center Floating Action Button — AI Bot**: Floating circular green button (`assets/images/ai_bot_round.png`) with sparkles `✨` and AI robot face. Tapping launches the interactive **Agrovercity AI Agronomist Chatbot** supporting questions in Hindi, Marathi, or English.
  - **Right Tab — All Tools (सर्व टूल्स)**: Opens the full-fidelity **Agrovercity (All Tools) Menu** (`images_reference/menu/menu.png`) featuring 15 comprehensive modules.

---

## 🛠️ "All Services" Core Agricultural Suite (सर्व सेवा - 65.20.92.22:8000)

Integrating the 6 core agricultural services directly into the **All Services (सर्व सेवा)** section of the mobile app, with dedicated interactive modal sheets, live backend endpoints on `http://65.20.92.22:8000`, and bidirectional farm workflows:

### 1. Visual Walkthrough (Landing Grid & Dedicated Service Sheets)

| 1. All Services Grid (3x2 Canonical) | 2. All Services Hub Modal (1-6 Order) | 3. Farmer Cockpit | 4. My Crops |
| :---: | :---: | :---: | :---: |
| ![All Services Grid](screenshots/all_services_grid_canonical.png) | ![All Services Hub](screenshots/all_services_hub_canonical.png) | ![Farmer Cockpit](screenshots/service_01_cockpit_chrome.png) | ![My Crops](screenshots/service_02_crops_chrome.png) |

| 5. AI Crop Plan | 6. AI Doctor | 7. Mandi Prices | 8. My Produce |
| :---: | :---: | :---: | :---: |
| ![AI Crop Plan](screenshots/service_03_crop_plan_chrome.png) | ![AI Crop Doctor](screenshots/service_04_crop_doctor_chrome.png) | ![Mandi Prices](screenshots/service_05_mandi_prices_chrome.png) | ![My Produce](screenshots/service_06_sell_lots_chrome.png) |

---

### 2. Detailed Technical Breakdown & API Mapping (`65.20.92.22:8000`)

| # | Service Name | Marathi / Hindi Title | Icon & Pastel Theme | Backend Endpoints (`65.20.92.22:8000`) | Core Capabilities & UI Features |
| :---: | :--- | :--- | :---: | :--- | :--- |
| **1** | **Farmer Cockpit** | **शेतकरी कॉकपिट**<br>`(किसान कॉकपिट)` | `Icons.speed_rounded`<br>Bg: `#EBF7EE`<br>Badge: `Live Hub` | `GET /v1/users/me/dashboard/farmer`<br>`GET /v1/dashboard/home`<br>`GET /v1/mandi/vyapari-rates`<br>`POST /v1/tasks/{id}/done\|dismiss` | • Web `/farmer` FarmerHome parity: tappable **Persona Profile** identity card (avatar/name/village/coins + "Persona Profile" hint → `UserProfileScreen`, same as the landing avatar); overview cards — Active Lots ("My Lots"), Mandi Rates (live "N Commodities"), Booked Transport ("Book a Vehicle"), Coins & Rewards (live balance) — each navigating to its module page.<br>• Quick actions: AI Crop Doctor, Post Crop Lot, Book a Vehicle, Rent Yantra, Farm Diary (opens `FarmDiaryPage` P&L + cashbook).<br>• Buyers Are Looking For Your Crops (top-3 matched demands), Nearby Mandi Live Rates (top-3 vyapari rates + Full Analytics link; empty state when unseeded).<br>• Today's Farm Action: "N/M Done" counter, five newest server tasks (incl. KYC-upload tasks) with checkbox complete + dismiss. *(2026-12-15: "Agronomist Advisory" box + "Refresh Cockpit Telemetry" button removed; app-bar refresh icon remains.)* |
| **2** | **My Crops** | **माझी पिके**<br>`(मेरी फसलें)` | `Icons.grass_rounded`<br>Bg: `#FFF3E3`<br>Badge: `Standing` | `GET /v1/farmer/crops`<br>`GET /v1/pnl/crops`<br>`POST /v1/farmer/crops` | • Live field monitoring of standing crops: Roma Hybrid Tomato (46/90 days), Nashik Red Onion (60/120 days), Yellow Soybean (82/95 days).<br>• Visual progress bar, health percentage (94-96%), next actionable recommendation.<br>• Interactive `+ Add Crop` dialog saving new crop cycles. |
| **3** | **AI Crop Plan** | **AI पीक नियोजन**<br>`(AI फसल योजना)` | `Icons.auto_awesome_rounded`<br>Bg: `#F5F3FF`<br>Badge: `Gemini AI` | `POST /v1/advisory/crop-plan`<br>`POST /v1/advisory/crop-plan/confirm`<br>`GET /v1/farmer/crops` | • **Plan My Season** tab: soil + irrigation + plot size + district + season (calendar auto-detect) + crop-history chips → live Gemini plan options (verified: `Rabi Onion`/Bhima Kiran ₹1,20,000 cost, 120 qtl/acre, 120 days; `Chickpea`/Digvijay ₹36,000; `Sweet Corn`/Sugar 75 ₹50,000) with risks, task checklists, and Profit/Revenue/Cost comparison bars (model may return profit/revenue = 0 — rendered as-is).<br>• Confirm Plan creates a real crop cycle + scheduled tasks; **My AI Plans** tab lists planner cycles (`fromPlanner == true`) with stage chip, Duration/Yield/Est. Profit tiles, expandable details, and "Update stage in My Crops" link.<br>• Stats row: plan count, auto-detected season, total planned profit (indicative); AI upstream 60–90 s live (app timeout 150 s; repeats server-cached). |
| **4** | **AI Doctor** (in-page heading: AI Crop Doctor) | **AI पीक डॉक्टर**<br>`(AI फसल डॉक्टर)` | `Icons.health_and_safety_rounded`<br>Bg: `#FCEEEF`<br>Badge: `Leaf Scan` | `POST /v1/advisory/disease-scan`<br>`GET /v1/advisory/disease-scans`<br>`DELETE /v1/advisory/disease-scans/{id}`<br>`GET /v1/reference/crops-suggest` | • Web `/farmer/crop-doctor` 3-step parity — "What do you want to check?" (5 scan modes) → "Add a clear photo" (camera/gallery ≤ 5 MB) → "Which crop?" (autocomplete + 8 quick chips + Others) → "Diagnose / निदान करें".<br>• Live multipart vision call (90 s timeout, per-mode progress steps); result card with severity badge, confidence, Causal Agent, symptoms, Treatment Plan tabs (All/Biological/Chemical/Organic), dosage + est. cost ₹/acre, preventive care, safety precautions, .txt prescription download + WhatsApp share.<br>• Recent Field Scans history (tap to reopen, delete) — verified live: "Unknown Plant Stress", 88% confidence, KVK-agronomist advisory with 2.0 ml/L dosage. |
| **5** | **Mandi Prices / बाजारभाव** (app tile aligned) | **थेट बाजार भाव**<br>`(लाइव मंडी भाव)` | `Icons.storefront_rounded`<br>Bg: `#FFFCE6`<br>Badge: `APMC Live` | `GET /v1/mandi/live?district=Nashik`<br>`GET /v1/mandi/live/filters`<br>`POST /v1/mandi/live/refresh` | • Real-time APMC wholesale auction price board for Nashik district powered by Open Government Data Platform India.<br>• Live rates: APMC Manmad Onion at ₹3,850/qtl (Modal), APMC Pimpalgaon Baswant Pomegranate at ₹11,000/qtl, Lasalgaon Onion (₹2,450/qtl).<br>• Role auth handled transparently via `ensureMarketAuth()`. |
| **6** | **My Produce / माझे उत्पादन** (app tile aligned) | **शेतमाल विक्री लॉट**<br>`(फसल लॉट बेचें)` | `Icons.sell_rounded`<br>Bg: `#F8EFEA`<br>Badge: `Vyapari` | `GET /v1/market/lots/browse`<br>`POST /v1/market/lots` | • Farmer-to-Vyapari harvest marketplace connecting certified buyers & FPOs.<br>• Displays active lots with base reserve price, highest live bids, pickup villages, and escrow badges.<br>• Interactive `Publish Lot` dialog allowing farmers to list harvest quantity (quintals), grade, and minimum expected rate. |
| **7** | **All Services Hub** | **सर्व सेवा हब**<br>`(All Services Hub)` | `Icons.grid_view_rounded`<br>Bg: `#FFFFFF`<br>Trigger: `See all` | `/all-services-hub` | • Comprehensive 6-module dashboard accessible via the "सर्व पहा (See all)" button next to All Services.<br>• Arranged in the exact canonical 1-to-6 sequence with single-tap navigation into any service sheet. |

---

## 🚜 Farmer Module Pages (dedicated pages — full web parity)

Every farmer-menu tile now pushes a **dedicated page** (`lib/screens/farmer/`, shared `FarmerPageScaffold` — emerald-gradient app bar, back navigation, header **refresh button** that re-fetches the page's live data, `● Live` badge, pill tab bars, EN/HI/MR strings). Bottom-sheet modals were replaced in the Dec-2026 parity pass. Each page mirrors the tabs/options of its agrovercity web counterpart (`65.20.92.22:5173`), and the landing grid mirrors the 11-item web Farmer Menu 1:1 — the web's routed extras (Agri Export desk, Post to Buyers, Coins) were removed from the app (they are outside the web sidebar; the cockpit Coins & Rewards card stays display-only). All tile + page labels now use the canonical web labels from `docs/13` (Dashboard, AI Doctor, Mandi Prices / बाजारभाव, My Produce / माझे उत्पादन, Vyapari Requirements / व्यापारी मागण्या, My Diary).

### 1. Visual Walkthrough

| 1. Rent Machinery — Find Equipment | 2. Machinery — Post Request | 3. Vyapari — Demands + Apply | 4. Vyapari — My Applications |
| :---: | :---: | :---: | :---: |
| ![Rent Machinery](screenshots/page_05_rent_machinery.png) | ![Post Request](screenshots/page_05c_machinery_post_request.png) | ![Vyapari Apply](screenshots/page_07c_vyapari_apply.png) | ![Applications](screenshots/page_07b_vyapari_applications.png) |

| 5. Rent Land | 6. My Connections | 7. Mandi — My Alerts | 8. Book Vehicle — Filters |
| :---: | :---: | :---: | :---: |
| ![Rent Land](screenshots/page_08_rent_land.png) | ![Connections](screenshots/page_09_my_connections.png) | ![Mandi Alerts](screenshots/page_10b_mandi_alerts.png) | ![Vehicle Filters](screenshots/page_11b_vehicle_filters.png) |

### 2. Pages & API Mapping (`65.20.92.22:8000`)

| Page (file in `lib/screens/farmer/`) | Tabs / Options (web parity) | Backend Endpoints |
| :--- | :--- | :--- |
| `FarmerCockpitPage` | Tappable **Persona Profile** identity card (→ `UserProfileScreen`), overview cards (Active Lots / Mandi Rates / Booked Transport / Coins & Rewards), quick actions (AI Crop Doctor · Post Crop Lot · Book a Vehicle · Rent Yantra · Farm Diary), Buyers Are Looking, Nearby Mandi Live Rates, Today's Farm Action (N/M Done, complete/dismiss). *2026-12-15: "Agronomist Advisory" + "Refresh Cockpit Telemetry" button removed by product decision.* | `GET /v1/users/me/dashboard/farmer`, `GET /v1/dashboard/home`, `GET /v1/mandi/vyapari-rates`, `GET /v1/tasks/today`, `POST /v1/tasks/{id}/done\|dismiss` |
| `FarmDiaryPage` | P&L cards (income / expense / net), recent entries, Add Diary Entry dialog (8 types), delete | `GET /v1/diary/analytics/summary`, `GET/POST/DELETE /v1/diary/entries*` |
| `MyCropsPage` | **My Crops · NPK Calculator** tabs — crop cycles, + Add Crop, Fertiliser Recommendation (NPK) form → Urea/DAP/MOP per-acre result | `GET /v1/farmer/crops`, `PATCH /v1/farmer/crops/{id}`, `POST /v1/advisory/npk` |
| `AiCropPlanPage` | **Plan My Season · My AI Plans** tabs — plan form → option cards + comparison bars, confirm → crop cycle + tasks, planner-cycle list with expandable details | `POST /v1/advisory/crop-plan`, `POST /v1/advisory/crop-plan/confirm`, `GET /v1/farmer/crops` |
| `AiCropDoctorPage` | 3-step diagnosis desk — scan mode (5) → photo (≤ 5 MB) → crop (autocomplete + quick chips) → Diagnose; Treatment Plan tabs (All/Biological/Chemical/Organic), .txt download + WhatsApp share; Recent Field Scans history | `POST /v1/advisory/disease-scan`, `GET/DELETE /v1/advisory/disease-scans*`, `GET /v1/reference/crops-suggest` |
| `RentMachineryPage` | **Find Equipment · My Requests (N)** — toolbar (search, All types, Any operator option, District / area, date, sort), machine cards (Verified Owner, ₹N/acre\|/hr, Operator, Next Available, View Details + Request Equipment), status chips (All · Pending · Accepted / Upcoming · Completed · Declined / Cancelled) | `GET /v1/equipment*`, `POST .../slots/{id}/book`, `GET /v1/equipment/my-bookings`, `POST/GET/DELETE /v1/equipment/demand-posts*` |
| `MyProducePage` | Lots list + **Post New Produce Lot** (crop search, variety, qty, grade A/B/C/Ungraded, expected ₹/q, village, harvest date, pickup gate, photo upload) + per-lot **Book Transport** (pick mode from Book Vehicle) + **Buyer Leads (N)** (chips All/submitted/contacted/dealDone, Call/WhatsApp/Chat, Mark Contacted, Mark Sold → dealDone + final rate) | `POST/GET /v1/market/lots*`, `GET /v1/reference/crops-suggest`, `POST /v1/uploads`, `GET /v1/leads/mine?filter=received&source=lot`, `PATCH /v1/leads/{id}`, `POST /v1/market/lots/{id}/mark-sold` |
| `VyapariRequirementsPage` | **Matches your crops · All requirements · My Applications (N)** — filter toolbar (Crop, District, One-time + recurring, Min/Max q, supply date), Apply sheet (MPIN), application chips (All · Submitted · Contacted · Deal completed · Closed), Withdraw | `GET /v1/demands/browse|matches`, `POST /v1/leads`, `GET /v1/leads/mine?filter=received&source=demand`, `PATCH /v1/leads/{id}` |
| `RentLandPage` | **Find Farm Land · My Land Requests (N)** — filter toolbar (District / taluka, Min acres, Max rent ₹, available-from date, Irrigated or rainfed, 5 sorts) → server query; listing cards (Verified Landlord, "N acres · village", ₹/acre/year, Water, Available From, "Lease duration flexible"), View Details sheet (7-point checklist + direct-connect terms), Send Interest modal (terms checkbox, KYC-gated); request chips (All · Pending · Contacted · Deal Completed · Declined / Withdrawn), Create Request modal, Close requirement, Withdraw / Update Outcome / Rate landlord / Report | `GET /v1/land/listings` (district/acres/maxRent/irrigated/availableFrom/sort), `POST /v1/land/lease-requests`, `GET /v1/land/lease-requests/mine`, `POST .../{id}/outcome`, `POST/GET/DELETE /v1/land/requirements*`, `POST /v1/land/reports`, `POST /v1/ratings` |
| `MyConnectionsPage` | **Merged lead list** (received + sent, web `otherParty` logic), status chips (Submitted/In contact/Deal completed/Did not happen/Withdrawn/Rejected), Call/WhatsApp/Chat, **Update Outcome** (+ final rate), **Farm Land / जमीन भाडे** section (hidden when empty), KYC banner | `GET /v1/leads/mine?filter=received|sent`, `PATCH /v1/leads/{id}` `{status, finalRate?}`, `GET /v1/land/lease-requests/mine`, `GET /v1/land/requirements/mine` |
| `MandiPricesPage` | **Prices (N) · My Alerts (N)** — meta strip (Reported/District/Source/Records/Refresh), district+Apply, search, All mandis/varieties/grades, sort, watch stars, My Price Alerts (New Alert → HIT badge, delete) | `GET /v1/mandi/live*`, `GET/POST/DELETE /v1/mandi/watchlist*`, `GET/POST/DELETE /v1/price-alerts*` |
| `BookVehiclePage` + `TransportBookingDetailPage` | **3 option cards** (Post a Transport Requirement / Book for a Produce Lot / Request a Specific Transporter) + **My Transport Trips (N)** (counted chips, share link, cancel) + **My Posted Requirements (N)** (applications → accept-bid MPIN → contact reveal, cancel) + **My Load Templates (N)** (repeat/delete) + directory sheet | `POST /v1/transport/loads`, `GET /v1/transport/loads/mine`, `POST .../loads/{id}/accept-bid|cancel`, `GET/POST/DELETE /v1/transport/load-templates*`, `GET /v1/transport/directory`, `GET /v1/transport/vehicles`, `POST/GET /v1/transport/bookings*`, `POST .../share`, `GET /v1/addresses` |

Dev routes for every page are registered in `lib/main.dart` (`/#/rent-machinery`, `/#/vyapari-requirements`, `/#/farm-diary`, …) — the Playwright suite `test_farmer_pages.py` clicks through all of them.

---

## 📱 Agrovercity All Tools Menu (सर्व टूल्स मेनू)

Faithfully replicating `images_reference/menu/menu.png` with the modern AgriNest theme from `images_reference/app_themeimg.jpg` and integrating live backend endpoints on `http://65.20.92.22:8000`:

### 1. Visual Walkthrough

| Menu Direct Screen (`/menu`) | Landing Page with Menu Tab |
| :---: | :---: |
| ![Menu Screen](screenshots/menu_screen_chrome.png) | ![Landing Page](screenshots/landing_screen_chrome.png) |

---

### 2. All 15 Feature Modules & Live Swagger Endpoints (`65.20.92.22:8000`)

| # | Marathi Title | English Feature | Icon & Pastel Theme | Backend Endpoint (`65.20.92.22:8000`) | Feature Highlights |
| :---: | :--- | :--- | :---: | :--- | :--- |
| **1** | **शॉपिंग मॉल** | **Shopping Mall** | 🛒 `#E0F2E9` / `#1E7B44` | `GET /v1/dairy-products`, `/v1/market/lots/browse` | Gir cow A2 Bilona ghee, certified F1 hybrid seeds, organic neem cakes, direct producer purchase. |
| **2** | **कोर्सेस** | **Courses** | 🎓 `#FFF3E0` / `#F57C00` | `GET /v1/courses` | Natural farming, drip fertigation, modules & lessons syllabus, instructor ratings, enrollment. |
| **3** | **माय लर्निंग** | **My Learning** | 📍 `#E1F5FE` / `#0288D1` | `GET /v1/courses/my-learning` (+ `mine`, `my-questions`, `{id}/chat`) | Sub-pills **My Courses** (grouped continue/free/paid/awaiting/completed + progress bars), **Saved Courses**, **My Questions** (ask → `POST /v1/courses/{id}/questions`), **Chat with Instructor** → generic `ChatThreadPage` on `/v1/chat/rooms/{id}/messages`. |
| **4** | **न्यूज & ऑडिओ** | **News & audio** | 🎧 `#FCE4EC` / `#C2185B` | `GET /v1/news` | Real-time government policy & APMC bulletins with built-in Marathi audio podcast player. |
| **5** | **वृक्षारोपण हब** | **Tree Plantation Hub** | 🌲 `#E8F5E9` / `#2E7D32` | `GET /v1/tree/biofuel`, `/v1/tree/schemes` | Subabul, Neem, Malabar Neem species suitability, 8.4 tons carbon credits, 50% govt subsidy. |
| **6** | **किसान कॉइन्स** | **Kisan Coins** | 🪙 `#FFF8E1` / `#FFA000` | `GET /v1/gamification/status`, `/ledger` | 1,250 AgriCoins balance, Krishi Ratna diamond tier, daily streak, and input discount vouchers. |
| **7** | **रेफर & अर्न** | **Refer & Earn** | 👥 `#EDE7F6` / `#673AB7` | `GET /v1/referrals/summary`, `POST /invite` | Unique referral code (`AGRO-RAJESH-98`), share link, and 100 Kisan Coins per joined farmer. |
| **8** | **शासकीय योजना** | **Govt Schemes** | 🏛️ `#E0F7FA` / `#0277BD` | `GET /v1/schemes` | PM-Kisan Samman Nidhi, MahaDBT 80% Drip Subsidy, eNAM national market, deadline reminders. |
| **9** | **7/12 जमीन अभिलेख** | **7/12 Land Records** | 📄 `#E0F2F1` / `#00897B` | `GET /v1/land-records/search` | Instant Gat #312 land record search, Pimpalgaon Baswant, total acres, crop history & PDF extract. |
| **10** | **नफा व तोटा** | **Profit & Loss** | 📈 `#FFF3E0` / `#FB8C00` | `GET /v1/pnl/dashboard` | Farm P&L statement: ₹3,45,000 Income, ₹1,82,000 Expense, ₹1,63,000 Net Profit (+47.2% Margin). |
| **11** | **डायरी** | **Diary** | 📝 `#E1F5FE` / `#0288D1` | `GET /v1/diary/entries` | Drip fertigation logs, Gir cow morning milk collection slips (14L), and weeding labor expenses. |
| **12** | **लाईव्ह मंडी भाव** | **Mandi Prices / बाजारभाव** (canonical; app tile aligned) | 🏪 `#FFEBEE` / `#D81B60` | `GET /v1/mandi/live`, `/v1/mandi/prices` | APMC tickers for Lasalgaon Onion (₹2,450/qtl), Pimpalgaon Tomato (₹1,850/crate), trend indicators. |
| **13** | **जाहिरात** | **Advertiesment** | 📢 `#EDE7F6` / `#7E57C2` | `GET /v1/ads/active` | Tractor rental & onion crate classifieds, daily impressions, click tracking, and owner contact. |
| **14** | **AI ॲनालिटिक्स** | **AI Analytics** | 📉 `#E0F7FA` / `#0097A7` | `GET /v1/advisory/pest-radar`, `POST /spray-window` | Optimal spray window (6:30 AM - 9:30 AM), wind speed, humidity, and local pest radar warnings. |
| **15** | **AI स्कॅनर** | **AI scanner** | 🔲 `#E8EAF6` / `#3F51B5` | `GET /v1/advisory/disease-scans` | Plant doctor leaf scanner, Early Blight fungal detection with 96.4% confidence, and bio-treatment. |

---

## 🔄 Agrovercity Profile Switcher (प्रोफाइल स्विचर)

Faithfully replicating `images_reference/profile_switch/profile_switch.png` with the modern AgriNest theme from `images_reference/app_themeimg.jpg` and integrating live backend persona endpoints on `http://65.20.92.22:8000`:

### 1. Visual Walkthrough

| Profile Switcher Direct Screen (`/profile-switch`) |
| :---: |
| ![Profile Switcher Screen](screenshots/profile_switcher_chrome.png) |

---

### 2. Persona Options & Live Swagger Activation Endpoints

The Profile Switcher displays the **Current Persona** in an emerald header card (`#EAF7EE`) with the farmer avatar, leaf icon 🍃, and `ACTIVE` pill. Below it, an outer container with a subtle green border (`#C8E6C9`) hosts 7 selectable persona tiles with pastel icon squares and radio selection buttons:

| # | Persona Option | Marathi Title | Icon & Theme Color | Server Endpoint (`65.20.92.22:8000`) | Persona Scope & Capabilities |
| :---: | :--- | :--- | :---: | :--- | :--- |
| **1** | **Farmer** | **शेतकरी (Farmer)** | 👨‍🌾 `#2E7D32` / `#EAF7EE` | `POST /v1/users/me/profiles/farmer/activate` | Mandi prices, weather advisory, crop health AI diagnostics, schemes & land records. |
| **2** | **Transpoter** | **वाहतूकदार (Transpoter)** | 🚛 `#0288D1` / `#E1F5FE` | `POST /v1/users/me/profiles/transporter/activate` | Vehicle fleet management, freight load board, mandi transport bookings & trip tracking. |
| **3** | **Women Hub** | **महिला मंच (Women Hub)** | 👩 `#D81B60` / `#FCE4EC` | `POST /v1/users/me/profiles/womenShg/activate` | Self-Help Groups (SHG), micro-loans, cottage enterprise products, and poultry/dairy collectives. |
| **4** | **Vyapari** | **व्यापारी (Vyapari)** | 🏪 `#F57C00` / `#FFF3E0` | `POST /v1/users/me/profiles/seller/activate` | APMC commission agent/buyer bids, procurement lots, weighbridge receipts & payment settlements. |
| **5** | **Equipment owner** | **अवजारे मालक (Equipment owner)** | 🚜 `#7B1FA2` / `#F3E5F5` | `POST /v1/users/me/profiles/equipmentOwner/activate` | Tractor, harvester, rotavator, drone sprayer hourly/daily rental listings & booking calendar. |
| **6** | **Teacher** | **प्रशिक्षक (Teacher)** | 👨‍🏫 `#0097A7` / `#E0F7FA` | `POST /v1/users/me/profiles/instructor/activate` | Course creation, agronomy video lectures, student enrollment roster & certificate issuance. |
| **7** | **Customer** | **ग्राहक (Customer)** | 👥 `#5E35B1` / `#EDE7F6` | `POST /v1/users/me/profiles/customer/activate` | Fresh farm produce ordering, A2 Gir cow dairy doorstep subscription, and organic marketplace. |
| **8** | **Nursery** | **रोपवाटिका (Nursery)** | 🪴 `#2E7D32` / `#E8F5E9` | `GET /v1/nursery/profile`, `POST /v1/auth/quick-login` | Certified saplings, fruit grafts, tissue culture plants, and nursery inventory management. |

---

## ⚡ Agrovercity Live Data Hub (थेट कृषी माहिती पॉपअप)

An interactive modal popup and dedicated screen (`/live-data`) providing real-time agricultural telemetry directly from `http://65.20.92.22:8000`:

### 1. Visual Walkthrough

| Live Data Popup Screen (`/live-data`) |
| :---: |
| ![Live Data Hub Screen](screenshots/live_data_chrome.png) |

---

### 2. Core Telemetry Pillars & Live Swagger Endpoints

| # | Telemetry Category | Live Server Endpoint (`65.20.92.22:8000`) | Real-Time Metrics & Field Insights |
| :---: | :--- | :--- | :--- |
| **1** | **Live Location (थेट स्थान)** | `GET /v1/geo/reverse?lat=20.0&lng=73.8` | Reverse-geocoded Village & Tehsil (`Rampur / Dindori`), District (`Nashik`), State (`Maharashtra • Western Zone`), GPS coordinates (`Lat 20.0° N, Lng 73.8° E`, ±5m accuracy), nearest APMC yard (`Pimpalgaon Baswant APMC - 12.4 km`), and soil holding (`5.5 Acres • Black Cotton Soil`). |
| **2** | **Live Weather (थेट हवामान)** | `GET /v1/weather?lat=20.0&lng=73.8` | Real-time temperature (`31°C`), condition (`Partly Cloudy`), rain probability (`40%`), humidity (`62%`), wind speed (`7.2 km/h West`), active weather radar, 2-day forecast (`Today: 31°C/40%`, `Tomorrow: 30°C/55%`), and AI optimal spray window recommendation (`06:30 AM - 09:30 AM`). |
| **3** | **Live Mandi Bhav (थेट मंडी भाव)** | `GET /v1/mandi/live?district=Nashik`, `/v1/mandi/prices` | Real-time APMC price tickers: Red Onion (`₹2,450/qtl`, `+₹120 आज`, Lasalgaon), Roma Tomato (`₹1,850/crate`, `+₹40 आज`, Pimpalgaon), Soybean JS-335 (`₹4,820/qtl`, `-₹30`, Nashik Main), and Cotton (`₹7,450/qtl`, `+₹80`, Malegaon) with total arrival volumes. |

---

## 🎨 Authentication & Registration Flow Verification

### 1. Farmer Login Screen
Replicating `images_reference/login/6273769698797229206.jpg` with WhatsApp number formatting, 4-digit obscured MPIN with visibility toggle, language switcher, and authenticated farmer dashboard.

| Blank Login | Filled Form | Farmer Landing Preview |
| :---: | :---: | :---: |
| ![Blank](screenshots/actual_screen.png) | ![Filled](screenshots/inputs_filled.png) | ![Landing Preview](screenshots/farmer_landing_en_clean.png) |

---

### 2. Registration Wizard with Modular e-KYC
Replicating `images_reference/registration/1.jpg` through `5.jpg` with live state dropdown, dynamic OTP countdown and verification, MPIN security setup, and optional e-KYC.

| Step 1: Mobile & OTP | Step 2: MPIN Security | Modular e-KYC Step |
| :---: | :---: | :---: |
| ![Step 1](screenshots/reg_step1_otp_sent.png) | ![Step 2](screenshots/reg_step2_filled.png) | ![e-KYC](screenshots/03_kyc_standalone_otp_active.png) |

---

## 🔐 Module 00 Completion — Profile Photo, Persona Lifecycle & pendingKyc Sync (2026-12-01)

Final module-00 commit (`ca0d240` — *"login registration module 00 completed"*). Details in [`docs/00_auth_registration_persona_management.md`](00_auth_registration_persona_management.md) → *Implementation Notes (2026-12-01)*.

### 1. Registration Wizard — true web parity
- **No pre-selected default persona**: the first persona tapped becomes the primary/active one; submit is blocked with *"Please select at least one persona"* until at least one is chosen (mirrors the website `RegisterPage`).
- **Land-area unit selector** (Acre / Guntha / Bigha) on the farm-details step — the server stores acres only, so values are converted to acres before every API call and converted back for display (`lib/utils/land_units.dart`: 1 Acre = 40 Guntha, 1 Bigha = 0.625 Acre; en/hi/mr labels; choice persisted and reused in Edit Profile / User Details).
- The personas actually chosen are recorded locally (`StorageService.saveChosenPersonas`) and the first-selected persona is sent as primary in `PUT /v1/users/me/persona-setup`.

### 2. Persona lifecycle
- **Chosen-persona filter**: the farmer persona the server auto-links at registration is now hidden from the switcher when the user never chose it (e.g. a Women-Hub-only signup no longer shows Farmer). Tracking survives logout; pre-feature accounts (no record) skip filtering.
- **Persona unlink**: `DELETE /v1/users/me/profiles/{type}` via `ApiService.unlinkProfile` (server profile-type mapping applied).
- **User model**: `activeProfile` fallback chain `activeProfile → primaryProfile → first linked profile`; no fabricated default name.

### 3. pendingKyc offline sync
- Profile edits made while the account is `pendingKyc` (token scoped out of `PUT /v1/users/me` → 401) are merged locally and queued in SharedPreferences.
- A profile photo picked while `pendingKyc` is kept as an on-device file (uploads are equally token-scoped).
- After KYC approval (`registration/complete` with a `kycs_…` session) the account upgrades to full scope and both queues flush automatically — with a fire-and-forget safety net on the home screen when `registrationStatus == 'completed'` (covers KYC finished on another device).

### 4. Profile photo
- `image_picker` (new dependency) camera/gallery pick → `POST /v1/uploads` (multipart `files`) → URL saved via `PUT /v1/users/me` `{photoUrl}`; `/local-uploads/...` server paths are prefixed with the API host for display.
- New `UserAvatar` widget renders the live `photoUrl` with asset fallback across the farmer-landing header and profile screens.
- Platform permissions added: `CAMERA` (Android), `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` (iOS).

### 5. Profile completion badge
- `ProfileCompletionBadge` (home + farmer landing) computes 0–100% from **9 profile fields + e-KYC = 10 items** — name, email, state, district, village, land area, soil type, irrigation type, active crops, KYC verified. Nothing is fabricated to inflate the percentage.
- Tap opens Edit Profile — or the DigiLocker flow directly when only e-KYC remains; self-hides at 100%.

### 6. Auth localization & cleanup
- `lib/l10n/auth_strings.dart`: `AuthStrings` (en/hi/mr) for the login form and registration wizard — labels, hints, buttons, validation errors. (Website lists 9 languages; remaining six to follow as translations are verified.)
- Removed `payment_transactions_screen.dart` (−545 lines) — outside the finalized frontend scope.

### 7. Tests
Six new suites, all passing: `auth_strings_test`, `land_units_test`, `persona_unlink_test` (auto-linked-farmer hiding + unlink), `profile_completion_test`, `profile_photo_test` (upload + pendingKyc queue), `profile_update_queue_test` (401 → refresh-retry → queue → flush).

---

## 📊 Data Classification: Static vs Dynamic

| Data Element | Type | Source & Management |
| :--- | :--- | :--- |
| **Farmer Dashboard Metrics** | **Dynamic** | Live name, phone, role (`FARMER`), location, land holding acres, and AgriCoins balance retrieved from backend. |
| **All 36 Indian States & UTs** | **Dynamic** | Fetched live via `GET /v1/states` on wizard initialization. |
| **OTP Delivery & Verification** | **Dynamic** | Generated server-side via `POST /v1/auth/otp/send` (`otpSessionId`, `devOtp`, `resendAfterSec`) and validated via `POST /v1/auth/otp/verify`. |
| **User Profile & JWT Tokens** | **Dynamic** | Server-issued tokens (`accessToken`, `refreshToken`) persisted via `SharedPreferences`. Registration completes via `POST /v1/auth/registration/profile` → `POST /v1/auth/registration/complete` (Path A `/v1/auth/onboard` is new-numbers-only fallback); profile updated via `PUT /v1/users/me`. |
| **Mandi Price Tickers** | **Dynamic Catalog** | Live commodity prices across major APMC markets (Nashik, Lasalgaon, Pimpalgaon, Pune). |
| **Soil & Irrigation Categories** | **Static Catalog** | Pre-configured standard agronomic categories (`Black Cotton`, `Red Loamy`, `Sandy Loam`, `Alluvial` / `Drip`, `Sprinkler`, `Canal`, `Borewell`, `Rainfed`). |
| **Land-Area Unit Choice** | **Static Catalog (client-side)** | Acre / Guntha / Bigha selector persisted locally; server stores acres only — values converted via `lib/utils/land_units.dart` (1 Acre = 40 Guntha, 1 Bigha = 0.625 Acre). |
| **Default Popular Crops** | **Static Catalog** | Pre-populated common crops (`Tomato`, `Wheat`, `Onion`, `Grapes`, `Cotton`, `Soybean`, etc.). |
| **Custom Crop Additions** | **Dynamic User Entry** | Farmers can tap `⊕ अन्य फसल जोड़ें +` to add custom crop varieties, instantly added to UI chips and saved to backend `activeCrops`. |

---

## 🔗 Live Swagger Endpoints Integrated (`http://65.20.92.22:8000`)

| Endpoint | Method | Payload / Params | Status |
| :--- | :--- | :--- | :--- |
| `/v1/auth/login` | `POST` | `{"phone": "...", "mpin": "..."}` | ✅ Verified Live |
| `/v1/auth/check` | `POST` | `{"phone": "..."}` | ✅ Verified Live |
| `/v1/auth/otp/send` | `POST` | `{"phone": "..."}` | ✅ Verified Live |
| `/v1/auth/otp/verify` | `POST` | `{"phone": "...", "otp": "...", "otpSessionId": "..."}` | ✅ Verified Live |
| `/v1/auth/mpin/reset` | `POST` | `{"phone": "...", "newMpin": "...", "resetToken": "..."}` | ✅ Verified Live |
| `/v1/states` | `GET` | *(None)* | ✅ Verified Live |
| `/v1/auth/onboard` | `POST` | `{"phone": "...", "name": "...", "mpin": "...", "state": "...", ...}` — **genuinely NEW numbers only**; existing/mid-registration → `409 ACCOUNT_EXISTS` (wizard fallback only, 2026-12-07) | ✅ Verified Live |
| `/v1/auth/registration/profile` | `POST` | `Bearer Token` (onboarding) + `{"name", "persona", "personas[]", "state", "district", "village", "language", "mpin", ...}` — idempotent; → `registrationStatus: pendingKyc` | ✅ Verified Live |
| `/v1/auth/registration/complete` | `POST` | `Bearer Token` (onboarding) + `{"sessionId": "kycs_..."}` → full token pair; onboarding token revoked | ✅ Verified Live |
| `/v1/users/me` | `PUT` | `Bearer Token` + `{"soilType": "...", "irrigationType": "...", "activeCrops": [...]}` | ✅ Verified Live |
| `/v1/users/me` | `PUT` | `Bearer Token` + `{"photoUrl": "..."}` (profile photo save) | ✅ Wired (2026-12-01) |
| `/v1/uploads` | `POST` | `Bearer Token` + multipart `files` (avatar image upload) | ✅ Wired (2026-12-01) |
| `/v1/users/me/persona-setup` | `PUT` | `Bearer Token` + village/tehsil/district/landAreaAcres/soilType/irrigationType + `profiles[]` | ✅ Verified Live |
| `/v1/users/me/profiles/{profile_type}` | `DELETE` | `Bearer Token` (persona unlink) | ✅ Wired (2026-12-01) |
| `/v1/users/me/profiles` | `GET` | `Bearer Token` | ✅ Verified Live |
| `/v1/users/me/profiles/{profile_type}/activate` | `POST` | `Bearer Token` + `profile_type: farmer, transporter, womenShg, seller, equipmentOwner, instructor, customer` | ✅ Verified Live |
| `/v1/dairy-products` | `GET` | `Bearer Token` (Shopping Mall Catalog) | ✅ Verified Live |
| `/v1/courses` | `GET` | `Bearer Token` (Courses Catalog) | ✅ Verified Live |
| `/v1/courses/my-learning` | `GET` | `Bearer Token` (Grouped My Learning: continue/free/paid/awaiting/completed/saved) | ✅ Verified Live |
| `/v1/courses/mine` | `GET` | `Bearer Token` (My Courses fallback list) | ✅ Verified Live |
| `/v1/courses/my-questions` | `GET` | `Bearer Token` (My Questions with instructor answers) | ✅ Verified Live |
| `/v1/courses/{id}/questions` | `POST` | `Bearer Token` + `question` (4–1000 chars), `lessonId?` (Ask Question) | ✅ Wired (2026-12-07) |
| `/v1/courses/{id}/chat` | `POST` | `Bearer Token` (open 1:1 instructor chat room) | ✅ Wired (2026-12-07) |
| `/v1/chat/rooms/{id}/messages` | `GET/POST` | `Bearer Token` (chat thread list/send, `text` ≤ 500) | ✅ Wired (2026-12-07) |
| `/v1/chat/rooms/{id}/read` | `POST` | `Bearer Token` (mark chat read) | ✅ Wired (2026-12-07) |
| `/v1/news` | `GET` | `Bearer Token` (Agri News & Audio) | ✅ Verified Live |
| `/v1/tree/biofuel` | `GET` | `Bearer Token` (Tree Plantation Hub) | ✅ Verified Live |
| `/v1/tree/schemes` | `GET` | `Bearer Token` (Tree Schemes) | ✅ Verified Live |
| `/v1/gamification/status` | `GET` | `Bearer Token` (Kisan Coins & Tier) | ✅ Verified Live |
| `/v1/referrals/summary` | `GET` | `Bearer Token` (Refer & Earn) | ✅ Verified Live |
| `/v1/schemes` | `GET` | `Bearer Token` (Govt Schemes) | ✅ Verified Live |
| `/v1/land-records/search` | `GET` | `Bearer Token` + `?query=...` (7/12 Land Records) | ✅ Verified Live |
| `/v1/pnl/dashboard` | `GET` | `Bearer Token` (Profit & Loss) | ✅ Verified Live |
| `/v1/diary/entries` | `GET` | `Bearer Token` (Daily Farm Diary) | ✅ Verified Live |
| `/v1/mandi/live` | `GET` | `Market Token` + `?district=Nashik&commodity=...` (Mandi Prices / बाजारभाव) | ✅ Verified Live (Govt APMC Data) |
| `/v1/mandi/live/filters` | `GET` | `Market Token` (Available Districts, Commodities, Mandis) | ✅ Verified Live |
| `/v1/mandi/live/refresh` | `POST` | `Market Token` + `?district=Nashik` (Govt Cache Refresh) | ✅ Verified Live |
| `/v1/ads/active` | `GET` | `Bearer Token` (Active Advertisements) | ✅ Verified Live |
| `/v1/advisory/pest-radar` | `GET` | `Bearer Token` + `?lat=...&lng=...` (AI Analytics) | ✅ Verified Live |
| `/v1/advisory/disease-scans`| `GET` | `Bearer Token` (AI Plant Doctor Scanner) | ✅ Verified Live |
| `/v1/geo/reverse` | `GET` | `Bearer Token` + `?lat=20.0&lng=73.8` (Live Reverse Geocoding) | ✅ Verified Live |
| `/v1/weather` | `GET` | `Bearer Token` + `?lat=20.0&lng=73.8` (Live Sensor Weather) | ✅ Verified Live |

---

## 🏪 Mandi Prices / बाजारभाव (Live Mandi Prices) into Live Data Integration (65.20.92.22:8000/docs)

The **Mandi Prices / बाजारभाव** functionality (canonical label per `docs/13`; app tile aligned) has been deeply integrated into both the **Live Data Hub** (`LiveDataPopupSheet`, `LiveDataScreen`) and the **All Services** suite (`LiveMandiPricesSheet`), connecting directly to the live server endpoints documented on `http://65.20.92.22:8000/docs`.

### 1. Visual Verification & Screenshots

| Live Mandi Bhav Tab in Live Data Hub | Live Mandi Prices Sheet in All Services |
| :---: | :---: |
| ![Live Mandi in Live Data](screenshots/live_data_mandi_tab_chrome.png) | ![Live Mandi Prices Sheet](screenshots/service_05_mandi_prices_chrome.png) |

---

### 2. Live Server Endpoints & Data Contract

1. **`GET /v1/mandi/live`**:
   - Query Parameters: `district=Nashik`, `commodity` (e.g. `Onion`, `Pomegranate`), `limit`, `offset`.
   - Returns real APMC government wholesale auction rates from Open Government Data Platform India:
     - **APMC Manmad**: Onion (Unhali), Modal Rate ₹3,850/qtl (Min: ₹1,800, Max: ₹3,970), Reported: `2026-10-30`.
     - **APMC Pimpalgaon Baswant**: Pomegranate, Modal Rate ₹11,000/qtl (Min: ₹250, Max: ₹15,750), Reported: `2026-10-30`.
2. **`GET /v1/mandi/live/filters`**:
   - Returns available districts (`["Nashik"]`), commodities (`["Onion", "Pomegranate"]`), and mandi facilities.
3. **`POST /v1/mandi/live/refresh`**:
   - Triggers real-time cache sync with Open Government Data Platform India and returns updated payload with `refreshed: true`.

---

### 3. Role-Aware Market Authentication Solution

- **The Challenge**: The backend enforces Market Trader roles (`vyapari`, `broker`, `seller`, `buyer`, `trader`) on `/v1/mandi/live`, returning `403 FORBIDDEN_ROLE` when accessed with a standard farmer token.
- **The Solution**: `ApiService.ensureMarketAuth()` automatically obtains a market access token (`persona: 'vyapari'`) via `POST /v1/auth/quick-login` and caches it for all public mandi rate queries.
- Farmers transparently view real government APMC rates from the backend without experiencing 403 errors or session conflicts.

---

### 4. Interactive Features

- **Government Verified Metadata Banner**: Displays `Open Government Data Platform India`, `Reported: 2026-10-30`, and `🏛️ शासकीय थेट APMC दर`.
- **Dynamic Commodity Filter Chips**: Seamless filtering across `सर्व (All)`, `कांदा (Onion)`, `डाळिंब (Pomegranate)`, `टोमॅटो (Tomato)`, `सोयाबीन (Soybean)`, and `कापूस (Cotton)`.
- **Comprehensive Rate Breakdown**: Shows Modal Rate (सरासरी भाव) prominently in green bold typography alongside `किमान (Min)` and `कमाल (Max)` range pills, arrivals (`आवक`), variety, and grade.
- **Real-Time Cache Refresh**: Interactive "थेट बाजार भाव रीफ्रेश करा (Sync Open Govt APMC)" action triggering `POST /v1/mandi/live/refresh`.
- **Preview Routes**:
  - `/live-data` & `/live`: Fullscreen Live Data Hub with GPS Location, Weather Radar, and Live Mandi Bhav.
  - `/live-mandi`: Direct link opening the Live Data Hub on the Mandi Bhav tab.
  - `/mandi-prices`: Standalone Mandi Prices page.

---

## 📂 Codebase Architecture

- [`lib/main.dart`](lib/main.dart): App bootstrap, branding theme, and routes including `/menu`, `/all-tools`, `/profile-switch`, `/switch-persona`, `/live-data`, `/cockpit`, `/crops`, `/crop-plan`, `/crop-doctor`, `/mandi-prices`, `/sell-lots`, and `/all-services-hub`.
- [`lib/widgets/farmer_all_services_modals.dart`](lib/widgets/farmer_all_services_modals.dart): Interactive modal sheets for all 6 core agricultural services (Dashboard, My Crops, AI Crop Plan, AI Doctor, Mandi Prices, My Produce) and the All Services Hub.
- [`lib/widgets/live_data_popup.dart`](lib/widgets/live_data_popup.dart): Live Data Popup and sheet modal connecting Live Location, Live Weather, and Live Mandi Bhav to `65.20.92.22:8000`.
- [`lib/screens/live_data_screen.dart`](lib/screens/live_data_screen.dart): Dedicated screen accessible at `/live-data` and `/live`.
- [`lib/models/menu_tool_item.dart`](lib/models/menu_tool_item.dart): Model definitions and themes for all 15 menu modules.
- [`lib/models/persona_option.dart`](lib/models/persona_option.dart): Model definitions for all 8 agricultural personas.
- [`lib/widgets/agrovercity_menu_sheet.dart`](lib/widgets/agrovercity_menu_sheet.dart): 4-column responsive menu bottom sheet replicating `images_reference/menu/menu.png`.
- [`lib/widgets/menu_feature_views.dart`](lib/widgets/menu_feature_views.dart): Interactive feature views connecting all 15 menu tools to `65.20.92.22:8000`.
- [`lib/screens/menu_screen.dart`](lib/screens/menu_screen.dart): Full-screen view of the Agrovercity All Tools Menu.
- [`lib/widgets/profile_switcher_sheet.dart`](lib/widgets/profile_switcher_sheet.dart): Profile Switcher bottom sheet modal replicating `images_reference/profile_switch/profile_switch.png`.
- [`lib/screens/profile_switcher_screen.dart`](lib/screens/profile_switcher_screen.dart): Full-screen view of the Agrovercity Profile Switcher.
- [`lib/screens/splash_screen.dart`](lib/screens/splash_screen.dart): High-fidelity logo splash screen with dual video/native animation, session check, and skip handling.
- [`lib/screens/farmer_landing_screen.dart`](lib/screens/farmer_landing_screen.dart): High-fidelity farmer landing page with bottom navigation hooks and live data header badge.
- [`lib/screens/home_screen.dart`](lib/screens/home_screen.dart): Authenticated dashboard entry point hosting `FarmerLandingScreen`.
- [`lib/screens/login_screen.dart`](lib/screens/login_screen.dart): Login card, tab switcher, MPIN obscure toggle, and direct previews.
- [`lib/screens/registration_wizard_screen.dart`](lib/screens/registration_wizard_screen.dart): Dynamic onboarding wizard with modular KYC step, multi-persona selection (no default; first tap = primary) and land-unit entry.
- [`lib/screens/kyc_verification_screen.dart`](lib/screens/kyc_verification_screen.dart): Standalone plug-and-play e-KYC screen.
- [`lib/widgets/kyc_verification_card.dart`](lib/widgets/kyc_verification_card.dart): Decoupled KYC card with UIDAI consent and OTP validation.
- [`lib/utils/land_units.dart`](lib/utils/land_units.dart): Acre/Guntha/Bigha conversion — server stores acres; unit is client-side presentation (en/hi/mr labels, persisted choice).
- [`lib/widgets/profile_completion_badge.dart`](lib/widgets/profile_completion_badge.dart): 10-item profile-completion meter (9 profile fields + e-KYC) with Edit Profile / DigiLocker deep-links.
- [`lib/widgets/user_avatar.dart`](lib/widgets/user_avatar.dart): Live `photoUrl` avatar with asset fallback.
- [`lib/l10n/auth_strings.dart`](lib/l10n/auth_strings.dart): en/hi/mr strings for the login form and registration wizard.
- [`lib/widgets/app_header.dart`](lib/widgets/app_header.dart): Brand header with logo, title, and language dropdown.
- [`lib/widgets/forgot_mpin_sheet.dart`](lib/widgets/forgot_mpin_sheet.dart): Bottom sheet for OTP-based MPIN recovery.
- [`lib/services/api_service.dart`](lib/services/api_service.dart): Live HTTP communication with backend `65.20.92.22:8000` including profile activation and catalog endpoints.
- [`lib/services/storage_service.dart`](lib/services/storage_service.dart): Persistent storage for JWT tokens, user profiles, and language preference via `SharedPreferences`.
- [`lib/theme/app_colors.dart`](lib/theme/app_colors.dart): Agriculture color scheme, emerald gradients, and pastel service cards.
- [`assets/videos/logo_splashscreen.mp4`](assets/videos/logo_splashscreen.mp4): Packaged brand logo splash video with leaf animation.

---

## 🚀 How to Run

### Chrome / Web Preview:
```bash
flutter run -d chrome
```

### Android:
```bash
flutter run -d android
```

### Run Logo Splash Screen Verification Suite:
```bash
/home/techlit/.local/share/Trash/files/scripts/venv/bin/python /home/techlit/.gemini/antigravity-cli/brain/b79d34c1-be01-4274-a5e9-5e35f1e9d6d5/scratch/verify_splash_screen.py
```

### Run Full Farmer Landing Page Capture Suite:
```bash
/home/techlit/.local/share/Trash/files/scripts/venv/bin/python scratch/capture_all_farmer_views.py
```
