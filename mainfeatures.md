# Agrovercity — Finalized Personas & Frontend Features

> **Source of truth:** `website/` frontend code only (routes, navigation, registration, profile switcher).
> **Inclusion rule:** a feature is listed if it is **active on the frontend side** (visible/usable in the UI) — no matter whether a backend exists for it or not.
> **Exclusion rule:** backend-only capabilities and frontend features that were **removed/redirected** (legacy routes that only redirect) are not listed.
>
> Key sources: `website/src/lib/personas.ts` (`ALL_PERSONAS`), `website/src/views/auth/RegisterPage.tsx` (selectable personas), `website/src/views/auth/ProfileSwitchPage.tsx`, `website/src/lib/navItems.ts` (per-persona menus), `website/src/views/*/routes.tsx` (active routes).

---

## 1. Finalized Personas (9)

These are the personas a user can select at registration and switch between in the profile switcher — the canonical v1 platform personas:

| # | Persona | ID | Icon |
|---|---------|----|------|
| 1 | Farmer / Kisan | `farmer` | 🌾 |
| 2 | Farm Landlord | `landlord` | 🏡 |
| 3 | Transporter / Gadi | `transporter` | 🚚 |
| 4 | Agri Vyapari | `seller` | 🏪 |
| 5 | Equipment Owner | `equipmentOwner` | 🚜 |
| 6 | Milk Vendor / Doodh Vala | `milkSeller` | 🫗 |
| 7 | Woman Hub | `womenHub` | 🪔 |
| 8 | Agri Market Seller | `agriMarketSeller` | 🛍️ |
| 9 | Gurukul Instructor | `instructor` | 🎓 |

> **Backend roster note (2026-12-16):** the backend additionally recognizes 11 more persona keys (`broker`, `dairyManager`, `vet`, `fpoManager`, `exporter`, `directBuyer`, `bankManager`, `insuranceProvider`, `coldStorageProvider`, `gaushalaManager`, `nursery` — all live-proven via quick-login). These are **not product personas** and were **permanently removed 2026-12-22** per [`docs/gapmodule0.md`](docs/gapmodule0.md) §F/#55 — backend routers (livestock/vet/gaushala/dairy, post-harvest cold storage, finance/loans/bank-accounts, offline sync), their website/superadmin surfaces and tests are deleted; `/v1/broker/*` stays — it is the Agri Vyapari module's API family).

---

## 2. Common Features (active on the frontend for all personas)

### 2.1 Account & Access
- Mobile number registration & login with **OTP**
- **MPIN** login pad
- Registration wizard: Mobile → Profile → Identity Verification (KYC) → Complete
- **Multi-persona selection** at registration (one account, multiple personas)
- **Profile Switcher** (`/profiles`) — switch between linked personas
- Identity Verification / KYC (DigiLocker flow + KYC status page + KYC nudge modal)

### 2.2 Global App Shell (every logged-in user)
- **Language selector — 9 languages** supported
- **Notification Center** (popup) + Notifications Inbox page
- **Chat** page + chat alerts
- **AI Chatbot drawer** (floating assistant)
- Profile page, Settings page, Support Center, Billing page
- Address Book (saved addresses)
- Session info (login time / last logout) & logout
- Mobile **Bottom Navigation**: Home, Mandi, Trade, Market, Kisan AI
- Persona quick-links in the navbar profile menu

### 2.3 Ecosystem Hubs (sidebar shortcuts shown to every persona)
- **AI Analysis** (`/ai-analysis`)
- **AI Crop Scanner** (disease scan)
- **Agri Market / Krishi Mall** — product catalog, product detail, cart & checkout, wishlist, buyer orders & order detail
- **Courses** (Gurukul Academy catalog — student side; `Contact Instructor to Enroll` opens 1:1 chat with instructor via `/v1/courses/{id}/chat` or `contact-requests` unlock dialog — fixed from stub 2026-12-21) — app surface note (2026-12-21 follow-up): **enrolled courses (`hasAccess` / My Learning / purchased) are hidden from Course Catalog**; My Learning reads real **`progressPercent`** + `isCompleted` (fixed 0% bug) with lessons done/remaining and **Start Course / Continue Learning / Review Course** opening **`CoursePlayerPage`** (`GET /courses/{id}/learn` + `/progress` + `POST .../lessons/{id}/progress {completed}` — inline video player, audio/PDF/resources links, Mark complete/incomplete, % & remaining lessons/modules, Chat with Instructor, View Certificate when issued)
- **Agriculture News & Audio**
- **Government Schemes**
- **Climate** (water/weather)
- **My Land Records (7/12)**
- **My Diary**
- **Ads & Promotions**
- **Profit & Loss (P&L)**
- **Coins & Rewards** (Kisan Coins wallet)
- **Ratings & Reviews** center
- **Saved & Following**
- **Invite & Earn** (referrals)

> **App All Tools order (2026-12-18 user decision):** the mobile All Tools menu shows these hubs in this order — **AI Analysis · AI Crop Scanner · My Diary · Profit & Loss · Government Schemes · My Land Records (7/12) · Agriculture News & Audio · Ads & Promotions · Invite & Earn · Coins & Rewards · Courses · Agri Market · Climate & Water** (13 tiles — Tree Plantation removed 2026-12-18) — with each tile labelled **only in the user-selected language** (en/hi/mr; English tile "Climate & Water" per the user's wording). Ratings & Reviews and Saved & Following stay profile-menu surfaces, not All Tools tiles.

> **App surface notes (2026-12-18 user decisions):** **Agri Market** shows only the "Coming Soon" placeholder — the My Orders / My Wishlist entries, their pages and dev routes were removed. **Courses**: teacher-created courses are auto-published on create so they (and their category) appear in the student Course Catalog immediately; **My Learning** renders My Courses + Saved Courses as stacked blocks, and the My Questions / Ask Question surface was removed; **Agriculture News & Audio** keeps only the Agri News / Videos / Blogs tabs (Live Channels, Expert Talks, Workshops removed 2026-12-18); **Tree Plantation** was removed from the app entirely (tile + page), web unchanged. **Profit & Loss** is persona-aware (2026-12-18): Add Expense fields follow the active persona — farmer: crop picker fed by the farmer's real My Crops (hardcoded fallback removed) saved as a diary expense entry; transporter: trip picker → trip expense; women hub: enterprise line picker → enterprise expense; other personas show a "not available yet" state (no backend expense endpoint exists for them — docs/gapmodule0.md #30). Farmer summary cards + Crop-wise Economics read the diary analytics feed and the Season Report downloads the diary CSV, because the backend `/v1/pnl` store is orphaned (every crop expense id 404s, summary always zero — docs/gapmodule0.md #29). The Break-even Calculator computes locally (price = cost ÷ yield, margin at expected price). **Ads & Promotions** (2026-12-19): the Launch New Campaign form supports **Upload Banner Image** (→ `POST /v1/uploads`), enforces the server-required banner URL (min 5 chars; title ≥3, headline ≥5), and its Promotion Target lists the caller's real listings (produce lot / vehicle / equipment / course, only non-empty families) plus External Link. **Invite & Earn** (2026-12-19): direct invite requires the farmer's **name** and posts `{name, phone}` with E.164 +91 normalization; the invite code has **Copy + Share on WhatsApp** (server shareMessage). **Coins & Rewards** (2026-12-19): Redeem posts `{rewardType, coins}`; the Rewards Store shows only server-available rewards (seeded static catalog hidden — no delete API exists, docs/gapmodule0.md #31). **My Land Records** (2026-12-19): farmers can upload their own 7/12 records (PDF/JPG/PNG) to their vault (docType "712") with place name + Village/Taluka/District, add any number of records, see a Record Holder card with their profile details, and download the PDF any time (public vault URLs); location travels in the file name + a per-user local metadata sidecar (no server metadata fields — docs/gapmodule0.md #34). **Media uploads** (2026-12-19, all personas): every image upload offers **Take Photo (system camera) + Choose from gallery** through the shared `media_picker_sheet` helper (produce lots, diary, land, equipment, business photos, ad banners); document features use file_picker (land records, Document Vault — the vault's stub uploader is now a real file picker). **2026-12-19 (round 2):** scanner reads the server's real `diseaseName`/`chemicalTreatment` keys (history genuinely stores — POST/GET/DELETE live-verified) with Plot ID / Scan ID removed and a full Scan History view; **downloads save to the phone** via the native Save-to-Downloads dialog (`flutter_file_dialog` + `path_provider`) with a where-it-landed notification; every upload is pre-checked against the server 5 MB cap (`upload_guard`, gapmodule0 #35); Invite & Earn uses the server's invited/joined model — 7/12 verification copy removed (Joined / Awaiting joining chips), tappable share link, full-width invite code; Coins & Rewards dropped the tier/badge/"earned via" static blocks; campaign publish hardened (banner auto-shrink, stale-target dropdown guard, 15 s timeout — publish live-verified 201→204).

> Transporter exception: My Diary, Ads & Promotions, and Ratings & Reviews are hidden from the transporter's menu (routes still exist for deep links).

### 2.4 Public / Pre-login
- Landing page, Legal pages
- Login / Register
- Public **Milk Bill** view (shared bill link `/public/milk-bills/:token` → `GET /v1/public/milk-bills/{token}`) — app surface note (2026-12-21): backend token lookup ignores extra query params (live-verified), so the app appends `?customer=<full name>&date=<YYYY-MM-DD>` to real token URLs; `milk-seller` `mbill_` bills have no public token endpoint yet (`gapmodule0.md` #52), so their Share action uses a working WhatsApp `wa.me` link with full name + today's date and a client-side PDF named `milk_bill_<Full_Name>_<YYYY-MM-DD>.pdf` (never a fake 404 link) — app surface note (2026-12-22): **Send bill is WhatsApp-first** (marks sent then opens WhatsApp on the client's saved number with a prefilled bill message; 5 s launch timeout); Record payment prefills the **exact** due (no round-up — fixes the "payment exceeds outstanding due" 409); Bills/Payments and Punch Sheet segmented pills got exact-8 radius + selected-pill shadow
- **Track Delivery** page (public tracking-token link)

---

## 3. Persona-Specific Features (active on the frontend)

### 3.1 Farmer / Kisan 🌾
- **Dashboard** (farmer cockpit — overview cards, quick actions, buyers-looking, mandi rates, today's farm action; tappable Persona Profile card → profile screen; "Agronomist Advisory" + "Refresh Cockpit Telemetry" button removed 2026-12-15)
- **My Crops** — crop records + NPK calculator (crop dropdown = your own added crops under "My Crops" + "Other" free-text crop name)
- **AI Crop Plan** — AI-based crop planning
- **AI Doctor** — AI crop doctor
- **Rent Machinery** — equipment rental browsing/booking — app surface note (2026-12-21): My Requests adds a **Counter** filter tab alongside All · Pending · Accepted / Upcoming · Completed · Declined / Cancelled; filters now apply consistently to both equipment demand posts and slot bookings (Accepted / Upcoming includes `accepted`/`approved`/`booked`/`in_progress`/`work_started`); countered bookings show the owner's countered rate & reason with **Accept Counter** (`POST /v1/equipment/bookings/{id}/counter/accept`), **Decline Counter** (`/counter/decline`), and 1:1 **Chat** negotiation (`chatRoomId` → `ChatThreadPage`), plus farmer **Counter** on pending requests and **Rate owner** on completed jobs
- **My Produce** — produce lots management (cards show the stored photo + full details; no duplicate entries; the list reads the farmer's **own** lots from `GET /v1/market/lots` — not the buyer browse feed — 2026-12-16; **publish-on-post**: the backend returns new lots `open` immediately (verified 2026-12-17), so a posted lot is visible to buyers at once — the submit-for-review → relist chain runs only as the fallback for non-open creates, and publish failures surface the verbatim server error instead of a silent "saved" — the admin only monitors/edits/deletes afterwards; `pending_review` cards carry a one-tap **Publish** fallback (never on rejected), `taken_down` cards carry **Relist** — 2026-12-16/17)
- **Vyapari Requirements** — buyer demands board (incl. industrial applications tab; Apply-to-Supply sends the server contract: supply-basis enum `farmGate|buyerCollection|deliveryToBuyer` + required supply date — fixes the 422 "request validation failed", 2026-12-16)
- **Rent Land** — farmland leasing browse
- **My Connections** — trade connections
- **Mandi Prices** — market rates
- **Book Vehicle** — transport booking + booking detail/tracking
- Routed extras (active, outside the sidebar menu):
  - **Agri Export desk** — export opportunities, my export applications, export connections, export readiness (tabs)
  - **Post to Buyers** — post produce directly to buyers
  - **Coins** page

### 3.2 Farm Landlord 🏡
- **Dashboard**
- **Post Land Request** — land listings management with the **Add Land** form (Village*/District*/Taluka/State/Area(acres)*/Water Type*(Irrigated|Rainfed)/Expected Rent(₹)*/Rent Unit*/Available From*/Survey-Gat No./Water Source/Soil/Min-Max Duration/Permitted Crops/Farm Land Photo/Notes → List Land)
- **Requirement Requests** — incoming tenant/farmer requests — app surface note (2026-12-22): **Accept Contact** (direct-connect terms + optional MPIN → contacts revealed + 1:1 chat room opened) replaced the legacy lease-finalizing Accept; Farmer Requirements **Respond** requires the terms checkbox and opens the created farmer chat; requests/leads with a `chatRoomId` get Chat buttons
- **My Connections** — leasing connections — app surface note (2026-12-22): a lead with `chatRoomId` (pinned at Accept Contact, backend `6ef604c`) opens chat directly without an active lease
- (Land Verification removed 2026-12-14 — a web routed extra, not a sidebar item)
- **App surface note (2026-12-22):** All Services grid is a uniform 2×2 (no placeholder); Add Land **Suggest rent from market data** needs only village + acres and surfaces server errors inline

### 3.3 Transporter / Gadi 🚚
- **Dashboard cockpit** with tabs:
  - **Load Board (Auction)** — stats row (Trips Completed · Gross Revenue · Platform Commission · Est. Net Profit) · Trip Calendar — Next 7 Days · Fare Estimate · Fare Trends · Live Freight Load Board (Auction Bids)
  - **Active Trips** — My Trips & Bookings
  - **Bilty Generator** — digital bilty/consignment notes (delivered trips)
  - **Trip P&L** — stat cards + Completed Trips — Fare Record
- **Trip Detail** view
- **Vehicles & Drivers** — fleet management
- **Booking Requests** — Farmer Booking Requests (N) with the filter bar (Crop · Pickup contains · Drop contains · All vehicle types · date · Urgent only · Filter/Reset), the inbox-zero empty trio, and **Load Templates** (save a lane, one-tap re-post)
- **My Connections**
- Deep-link only (active routes, not in menu): Compliance, Profile, Ratings, Ads, Diary

### 3.4 Agri Vyapari (Seller) 🏪
- **Dashboard** — New Applications · Active Requirements · Recent Connections (web `/seller` parity; broker widgets removed 2026-12-14)
- **Find Produce** — dynamic produce-name filter chips derived from the live feed (**All + one chip per produce actually listed**, client-side — the old hardcoded Soybean/Onion/…/Chilli/Other row was removed 2026-12-17 by user decision) + District / state filter; the caller's own open lots are merged in with a **Yours** badge because the server feed hides them (2026-12-17). When the seller/vyapari profile is active the server refuses the own-lots endpoint (403 FORBIDDEN_ROLE), so the merge falls back to the on-device own-lots cache seeded by My Produce (2026-12-18, gapmodule0 #28 — proper backend fix pending)
- **Post Requirement** — "Post a Requirement" web form (Crop*, Variety, Quantity (q)*, Max Price (₹/q), Grade A/B/C, Delivery / Pickup Area*, Needed By, Quality Notes / Message) + My Requirements list with Close
- **My Connections**
- **Mandi Prices** — rates board
- (Profile & Verification was on the old web menu; the current "Vyapari Trade" menu has the 5 items above — removed everywhere 2026-12-10)

### 3.5 Equipment Owner 🚜
- **Dashboard**
- **My Equipment** — machine registry — app surface note (2026-12-21): Add Equipment **Rate (₹)\*** starts empty (hardcoded 600 prefill removed); machine cards have **Activate / Deactivate** toggle; all subscription/plan upgrade linking removed (`Maintenance & TDS` Pro tile removed; backend `equipmentRental_free` 1-machine cap **removed permanently** in backend commit `a7b31f7` 2026-12-22 — all plans all personas ₹0 + no limits, effective on next backend redeploy — `gapmodule0.md` #53)
- **Equipment Schedule** — availability calendar — app surface note (2026-12-21): 7-day / custom-date strip with live slot statuses (Available / Requested / Accepted) plus manual **Set Availability** batches (date range + start/end time **Available** windows via `slotTemplate`, **Unavailable** date blocks via `blockedDates`, and **Pause / Resume** machine listing)
- **Booking Requests** — incoming rental requests — app surface note (2026-12-21): only still-pending requests show **Approve / Counter / Reject** (countered rows show "Waiting for farmer" + Chat — fixes "only pending booking can be decided"); **Approve** opens **Accept & Connect Directly** (direct-connect terms + 4-digit MPIN → `{termsAccepted: true, mpin?}`) then **Farmer Contact Unlocked** (Call / WhatsApp / Chat); **Counter** sends revised rate and opens 1:1 chat negotiation
- **Progress Status** — job tracking — app surface note (2026-12-21): **File damage claim** fixed to the exact `DamageClaimIn` contract (Booking/Machine*, Incident Date*, Description*, Estimated Repair Cost ₹*, optional photo evidence — fixes "request validation failed"); TDS summary row retained per user decision
- **My Chat** — app surface note (2026-12-21, user request): All Services tile (replacing Maintenance & TDS) + See-all + persona menu + `/equipment-chat` route — lists booking-counterparty chats and all `/v1/chat/rooms` threads with search & unread badges, opening `ChatThreadPage` for owner↔farmer negotiation — app surface note (2026-12-22): a locked booking chat (409 CHAT_LOCKED — needs confirmation + e-sign) now opens an action sheet with **Accept Booking / Generate Contract / E-sign (MPIN) / Retry** instead of a dead end; pre-confirmation negotiation uses `POST /v1/chat/direct {equipmentBookingId}` (backend `46f5194`)

### 3.6 Milk Vendor / Doodh Vala 🫗
- **Dashboard**
- **Vendor Desk:**
  - **Today's Schedule** — daily delivery run — app surface note (2026-12-19): the desk keeps Today + Settings only; Clients / Bills / Milk & Rates were removed from its tab strip (pages still open from the dashboard go-to grid, landing services, persona router + dev routes)
  - **Clients** management
  - **Bills & Payments**
  - **Milk & Rates** configuration
- **Punch Sheet Desk:**
  - **Punch Sheet** — daily delivery punching
  - **Customer Passbook**
  - **Monthly Billing & Pay**
  - **Delivery Analytics**
- App surface note (2026-12-19): Add Client creates the vendor's first milk product inline when none exists (the server rejects clients without a `defaultProductId` from the vendor's own product list — gapmodule0 #40)
- App surface note (2026-12-19): every client card has a **History** view — timeline (added → paused (with reason) → resumed → deactivated) from the server-stored `pauseRanges` + delivery/bill/payment activity summaries (gapmodule0 #41)
- App surface note (2026-12-19): the Today tab's saves/updates/skip and bill generation were fixed to the server's real write contract — `quantityMilliLitres` + productId + ratePaisaPerUnit on deliveries, `correctionReason` on updates, `periodStart`/`periodEnd` on bills (gapmodule0 #42); the Morning/Evening pick now sticks, saved rows stay editable, and each row has a Skip action
- App surface note (2026-12-19): Milk & Rates — the Add-rate form is the website's full shape (Product* / Client "— Vendor default —" / Rate ₹/L* / Effective from*) posting the verified contract (the old payload 500'd the server — gapmodule0 #43); products can be deactivated/reactivated
- App surface note (2026-12-21): Milk and Rates is now the website's single-page three-card layout (no inner Products/Rates tabs) — **Products** (Name* + Unit edit dialog sending `{name, unit}`; visible **Deactivate / Activate** buttons), **Default rates (per litre)** with **Set default rate** (`clientId == null` rules as `Product` + `₹X/L · from YYYY-MM-DD`), and **Client-specific overrides** with **Add override** (`clientId != null` rules as `Client · Product` + `₹X/L · from YYYY-MM-DD`, `—` fallback only for missing clients — clients loaded with `status=all`). Rate cards now read the real server keys (`productId`/`ratePaisaPerUnit`) — gapmodule0 #44
- App surface notes (2026-12-19): Today's Schedule has an **All / Active / Paused / Deactivated** client filter (paused/deactivated rows are read-only; **2026-12-21 fixed to work live:** was broken because load omitted `status=all` (server default is active-only) and checked `'deactivated'` while server stores `'inactive'` — now loads `?status=all`, maps `inactive`/`deactivated` to Deactivated, and counts only active clients in Save Day denominator); **Create bill** is the website's full form with a live preview block (Cycle/Adjustment/Period/Notes); **Record payment** is the website's full form (disclaimer/Amount/Date/Method/Reference/Notes, `amountPaisa` contract)
- App surface note (2026-12-19, scope corrected 2026-12-21): `delivered`/`skipped`/`paused` and Missed/Holiday→`skipped` apply **only to Vendor Desk `/v1/milk-vendor/deliveries`** — Punch Sheet uses a different backend (next note)
- App surface note (2026-12-21): **Punch Sheet desk (`MilkPunchSheetPage` — Punch Sheet / Customer Passbook / Monthly Billing and Pay / Delivery Analytics) is now wired end-to-end to `/v1/milk-seller/*`** (`MilkSellerDesk` store: `mcl_` clients, `mdlv_` deliveries, `mbill_` bills — separate from Vendor Desk `/v1/milk-vendor/*` and not KYC-gated, gapmodule0 #45). **Deliveries** tab: unfiltered by default with From/To (`fromDate`/`toDate`) + Clear, rows Date/Client/Status (native Delivered/Missed/Holiday — never `skipped`)/Liters (`quantityLiters`)/Amount (`₹amountRupees`)/Note (`note`); **Record Delivery Entry** form (Client* Select… + first preselected / Date* MM/DD/YYYY / Status native / Liters (blank = default) — blank omits `quantityLiters` so server uses client default, `0<L≤100` guard / Note → `note` / **Save Entry** — stays open on error, upserts by client+date); **Bulk Mark Day** form (exact subtitle "Mark today's (or any day's) deliveries for all active clients at once" / date / working **Mark unlisted clients as missed** → `markUnlistedMissed` / per-active-client Status + editable Liters box + `L` (disabled unless Delivered) / dynamic **`Save N Entries`** e.g. `Save 1 Entries` → `POST /v1/milk-seller/deliveries/bulk`). **Clients** tab (`MilkSellerClientsTab` on `/v1/milk-seller/clients` with `ClientCreateIn` Add/Edit, archive Remove, punch calendar) and **Bills** tab (`MonthlyBillingPage` on `/v1/milk-seller/bills` + `/bills/generate` `{clientId, month, adjustmentsRupees, note}` + Send bill / Record payment `amount` in rupees) use the same store so clients, deliveries, calendars, bills and analytics all connect. Vendor Desk `MilkClientsPage` and `MilkBillsPage` stay on `/v1/milk-vendor/*` unchanged

- App surface note (2026-12-21): **Clients (Vendor Desk)** page gained **All / Active / Paused / Deactivated** filter pills (loads `/v1/milk-vendor/clients?status=all`, default All) with status chips and status-correct actions — Pause (active), Resume (paused), **Reactivate** on deactivated/inactive clients (via `POST .../resume`, live-verified), Deactivate icon hidden on inactive; History sheet also recognizes server `inactive` for the Deactivated timeline event/chip. Scope: Vendor Desk Clients & Today run use this filter because `/v1/milk-vendor/clients` has `active`/`paused`/`inactive`; Punch Sheet's `milk-seller` Clients tab has only `active`/`archived` server-side
- App surface note (2026-12-21): Punch Sheet **Bills** / **Monthly Billing and Pay** (`MonthlyBillingPage` on `/v1/milk-seller/bills`) now uses the exact website layout — **`Monthly Bills (N)` header with its own `Generate Bill` button** above the 7-column table (`Bill` = `mbill_…` `id` / Client / Month / Amount `summary.totalRupees` / Paid `paidAmountRupees` / Status / Actions), opening the **`Generate Monthly Bill` modal** (`Client*` / `Month*` `December 2026` picker / `Adjustment ₹ (+/-)` default `0` / `Note` / `Generate Bill` → `BillGenerateIn`). Guards against undeletable snapshot mistakes (gapmodule0 #45): duplicate client+month notice disables Generate Bill, and a pre-check of month deliveries shows a **Generate a ₹0 bill?** confirmation when 0 delivered entries exist (milk-seller bills snapshot deliveries at generation time and never recalculate; live-proven on real account bill `mbill_mcl_b9c7348be6b2_2026-12`). Status starts `draft` after generate and becomes `sent` via row **Send bill** action. `Bills & Payments` (`MilkBillsPage` on `/v1/milk-vendor/bills`) stays separate and unchanged

- App surface note (2026-12-21): **Punch Sheet → Deliveries** now has inner views **Day punch** (default — `day_punch_view.dart`) and **Entries** (existing Delivery Entries list + Record Delivery Entry + Bulk Mark Day). Day punch saves each customer's daily record on `/v1/milk-seller/*` (upsert by client+date — `POST /deliveries` single and `/deliveries/bulk` bulk): Date* `MM/DD/YYYY` + prev/next day, Include checkbox per customer, Saved / Unsaved changes / Not saved badges, native Status (Delivered/Missed/Holiday — never `skipped`), Liters (blank = default omits `quantityLiters`; `0<L≤100` guard; disabled unless Delivered), per-row Note (`note`), per-row Save, bulk **`Save N Entries`** (ticked rows) with `Mark unlisted clients as missed` → `markUnlistedMissed` and 0-ticked `minItems:1` guard, local `Mark all Delivered` / `Reset edits`, server-truth day summary chips, search + status/save-state filters, unsaved-edits prompt on date change, and **`Go to Bills`** link
- App surface note (2026-12-21): **Customer Passbook** (`CustomerPassbookPage` — canonical label kept; opened directly from `Customer Passbook` tiles/router/dev route rather than the generic 4-tab desk) is now a **dedicated filterable passbook on `/v1/milk-seller/*`** showing all customer master fields, summary cards and 4 tabs (**Deliveries / Bills / Payments / Punch calendar**). Filters: local search by **name, phone or area** (server `q` is name-only — gapmodule0 #47), Customer status (`All`/`Active`/`Archived`), `All customers` or single-customer chips, date presets (`All dates` default, Today, Last 7 days, This month, Last month) + From/To date range (`fromDate`/`toDate` with From≤To guard), Delivery status, Bill status, Newest/Oldest sort, `Clear filters`. Also includes `Edit client` (`PUT`), `Record delivery` shortcut, Bill Detail view (summary/`lineItems`/`payments` + `Record payment` / `Send bill`), day-tap detail on monthly punch calendar, and client-side **`Export PDF`** (`passbook_pdf.dart` + `saveBytesToDownloads` — downloads to phone via native save dialog with saved/cancelled notification; nothing uploaded to server)
- **App surface note (2026-12-21, Option A — unified `milk-seller` store + minimal standalone pages, supersedes the earlier split-store notes above):**
  - **One client/delivery/bill store (`/v1/milk-seller/*`, `mcl_` / `mdlv_` / `mbill_`, not KYC-gated):** All Services **Clients** (`MilkClientsPage`), **Punch Sheet**, **Monthly Billing and Pay**, **Bills & Payments** (`MilkBillsPage`), **Customer Passbook**, and **Delivery Analytics** now read/write the SAME store — a client added in All Services Clients appears immediately in Punch Sheet (`Day punch` & `Entries`), Monthly Billing's Generate form, and Bills & Payments' Create bill & Record payment forms. `ApiService.syncMilkVendorClientsToSeller()` mirrors pre-existing `milk-vendor` (`mvc_`) clients once (idempotent via `[src:mvc_…]` tag / normalized phone / lowercase name; real vendor rate rules only; `paused`/`inactive` → `archived`). Because `milk-seller` supports only `active`/`archived`, Clients filter is **All / Active / Archived** with **Archive / Reactivate**. `milkRouteObserver` (`RouteAware`) reloads lists automatically when returning from a pushed page. **Todays Schedule** and **Milk and Rates** stay on `/v1/milk-vendor/*` (gapmodule0 #45, #52).
  - **Outer desk tabs removed:** **Punch Sheet**, **Monthly Billing and Pay**, and **Delivery Analytics** are standalone pages with their own gold headers — the outer `Clients / Deliveries / Bills / Analytics` strip is gone (no `Deliveries` outer pill on Punch Sheet, no `Bills` pill on Monthly Billing, no `Analytics` pill on Delivery Analytics).
  - **Perfect alignment & minimal shapes:** Clients cards give **Calendar** and **History** a dedicated 2-block row (equal width, 44 px height, radius 12) above a separate **Edit / Archive** row (Calendar uses real `GET /v1/milk-seller/clients/{id}/calendar`; History shows real client/delivery/bill/payment timeline). Punch Sheet uses a 44 px segmented **Day punch / Entries** bar; Day punch shows compact date + 3-stat summary, search, one primary **Save N Entries** button, and collapses secondary filters/actions under **More options**; customer rows align Status / Liters / Save at 40 px height with inline note only when present. Customer Passbook puts search, status, date presets, From/To, delivery/bill status and sort inside a collapsible **Filters** panel (badge count when active), shows 4 primary summary tiles (**Milk delivered (L)**, **Delivered days**, **Billed (₹)**, **Balance (₹)**) with **More summary** for the other 4, and a 2×2 aligned tab grid (**Deliveries / Bills / Payments / Punch calendar**). Bills & Payments uses an aligned 44 px **Bills / Payments** switch.
  - **Bill opens on tap & shareable bill URL:** Monthly Billing, Bills & Payments and Passbook render aligned `MilkSellerBillCard`s that open a shared **Bill Detail** sheet on tap (`GET /v1/milk-seller/bills/{id}` — customer full name, phone, period, line items, summary, recorded payments, **Record payment**, **Send bill**, **Download PDF** `milk_bill_<Full_Name>_<YYYY-MM-DD>.pdf`, **Share link**). Real `milk-vendor` token URLs get `?customer=<full name>&date=<today>` appended (`appendCustomerAndDateToBillUrl`); `mbill_` monthly bills use a WhatsApp `wa.me` URL carrying full name + today's date until backend adds `POST /v1/milk-seller/bills/{id}/share-link` (gapmodule0 #52). Bills & Payments **Create bill** previews real `milk-seller` deliveries and surfaces fetch errors inline with **Retry preview** instead of silently failing.

### 3.7 Woman Hub 🪔
- **Dashboard** — app surface note (2026-12-19): the Indian-calendar card is tappable → full details + full Śaka-year calendar (client-derived; no panchang API)
- **My Business & Management** — home business listing/management
- **Kitchen Garden Planner** — app surface note (2026-12-19): the Śaka Indian-calendar banner was removed from this page (user decision, app-only); the dashboard calendar card stays
- **Home Enterprise Income** — income tracking — app surface notes (2026-12-19): profit graph has its own From/To filter; the ledger exports as a PDF generated in-app

### 3.8 Agri Market Seller 🛍️
- **Dashboard**
- **Shop Profile** — e-market shop setup
- **My Products** — product listings
- **Stock Management**
- **Orders Received**
- **Enquiry Management**
- **Quotation Management**
- **Offers & Discounts** — coupons
- (Earnings / Reviews / Reports / Insights removed 2026-12-14 — web routed extras, not sidebar items)

### 3.9 Gurukul Instructor 🎓
- **All Services layout (app, 2026-12-21 user decision, updated follow-up 2):** 4 blocks in **3 columns — 3 in row 1, 1 in row 2** (row 1: Dashboard · Academic Studio · Course Builder; row 2: **Student Chat** — chat window between gurukul instructor / Teacher persona and other user/student personas; all cards identical shape/size). **`Batches & Questions` removed from All Services, See-all, `persona_menu.dart`, and router**; Studio & Dashboard keep **Questions Desk** opening the same `StudentChatDeskPage`. Header `Student chat` icons on Studio/Builder/Dashboard/Roster/Enrollment Requests/Certificates also open chat directly
- **Dashboard** — 3 stat cards (My courses / Students / Open enquiries) + Go to: Academic Studio, Course Builder, Questions Desk
- **Academic Studio** — instructor console home: compact `+` in `My Courses` header (top `Create Course` and `Learner view` buttons removed in app per 2026-12-21 decision), My Courses with real module/lesson counts, **Console Modules** (4 aligned cards: **Enrollment Requests**, **Course Learners**, **Questions Desk**, **Certificates** — **Enrollment Requests** loads real `/v1/instructor/enrollment-requests` paid-course contact requests with per-learner **Chat** (opens chat window), **Call**, **WhatsApp**, **Grant Course Access** and **Dismiss**). **Live Sessions** and **Assignments** removed completely from the app; old Q&A list, Batches and New Batch removed
- **Create Course sheet** (app, 2026-12-21): Course title*, Crop/topic, Language (Hindi / Marathi / English / **Other (write your own)** custom language), Access (Free/Paid), Listed price*, **Course Upload** (cover image upload or URL, intro media URL), **Add Module** with module name + **module-wise video/audio/PDF upload (`file_picker` → `/v1/uploads`, **no client-side MB/GB upload limit** — `upload_guard.dart` removed across all personas 2026-12-21; server 5 MB cap & `instructor_free` 1-course 402 cap documented in `gapmodule0.md` #54) or pasted media URL** with explicit module/lesson `id`s (`POST /v1/courses` `modules`), aligned module & lesson cards. **Publish is admin-reviewed on server**: teacher `PUT status:'published'` is a silent no-op (`pendingReview` stays); **admin approves on `65.20.92.22:5272`** (Gurukul Courses → Approve → `POST /v1/admin/courses/{id}/review {action:'publish'}`) → course & its category appear in student Courses catalog. App verifies real `GET /v1/courses/{id}` status before toast
- **Course Builder** — My Courses management (compact `+` create, aligned Modules manager sheet reading real `GET /v1/courses/{id}` `modules`, Add Module & Add lesson with video/audio/PDF upload or URL via `POST`/`PUT .../modules` with `id`, edit/duplicate/delete with unpublish-before-delete handling, honest Submit for Review / Pending Admin Review / Unpublish / Resubmit for Review lifecycle)
- **Batches & Questions** — website `/instructor/enquiries` label retained as the 4th block; **in app opens the 1:1 Student Doubt Chat desk** (`StudentChatDeskPage` — user decision 2026-12-21: Batches, New Batch and old Q&A removed)
- Routed instructor tools (active in app after 2026-12-21 removals): **Students Roster** now also has per-card `Chat with student` icon, **Student Chat desk** also includes contacted-but-not-yet-granted learners, and learner-side **Contact Instructor to Enroll** (Courses catalog & Saved cards) now **opens chat window directly** (or terms + MPIN unlock dialog with `Complete KYC` help on `KYC_REQUIRED` → chat window — replaces old web-academy stub toast). Other active tools: **Enrollment Requests**, **Students Roster / Course Learners** (fixed `studentName`/`studentId`/`progressPercent`/`certificateId` keys), **Teacher Chat / Questions Desk** (`StudentChatDeskPage` — filter by student name, one stable 1:1 chat room per student `studentId` via `POST /v1/teachers/chat/open {studentId}` → `ChatThreadPage`; same room ID as student's `POST /v1/courses/{id}/chat` — cross-persona 1:1 chat, `fromId` bubble alignment fixed), **Certificates**. Removed in app: **Batches**, **Live Sessions**, **Assignments**
- **Certificates (Option 2 — user decision 2026-12-21):** **Create Certificate** form (Course*, **Student* listing only students who completed 100% of the course** (`isCompleted` / `progressPercent >= 100`) without an existing certificate — updated 2026-12-21 follow-up 2; auto Student Name / Course Name / Course Completed / Full date picker, Certificate ID from server on create, notes); **Issued Certificates** list with full details + real server verification status; **strict `Pending admin verification` gate** — Download PDF, WhatsApp (number dialog `wa.me`) and Email (`mailto:`) sharing stay **locked** until server returns an admin Verified tag (no local fake tag; backend & `5272` admin certificate tag endpoint **not yet implemented** — gap #48, forward-compatible app unlock once added); on-screen **Certificate Preview** viewable with Pending/Revoked banner; **rich landscape A4 branded PDF** (company logo `app_logo_horizontal.png` + app logo `app_logo_emblem.png` with alpha transparency, watermark, triple ornate border, gold seal + ribbons, instructor signature & **Team Agrovercity** signature blocks, detail strip, SHA-256 fingerprint, verify URL, disclaimer) saved to device Downloads via native save dialog once verified; Revoke with required `reason` (`{reason}` body fixes 422) and Public Verify by ID (`isValid`)
- Shared academy surfaces also live: course catalog (published courses after admin Approve), My Learning (My Courses + Saved Courses blocks), instructor profiles, course player (video/audio `mediaUrl` inline, PDF link + `resources` notes), course certificate

---

## 4. Appendix — Other Persona Surfaces Still Active on the Frontend

These are **not** in the finalized 9-persona registration/switcher list, but their routes and menus are still live in the website frontend:

- **Plant Nursery** (`/nursery`) — full console: Cockpit, Plants/Inventory, Batches & Stock In/Out, Orders, Reviews & Ratings, Offers & Discounts, Earnings & Payouts, AI Analysis, Care Diary, Ad Manager, Finance CEO (P&L), E-Market Shopping, Chatbot Support, Gyansetu Learning, Agri News, Coin Rewards, Invite & Earn, Tree Plantation, Land Records (7/12)
- **Agri Exporter** (`/exporter`) — Home, Post/My Export Requirements (RFQs), Applications Received, My Connections
- **Industrial / Direct Buyer** (`/directbuyer`) — Dashboard, Post/My Requirements, Applications Received, My Suppliers (+ routed: offer inbox, contracts desk, team, analytics, standing orders, intelligence)
- **Gaushala Manager** (`/gaushalaManager`) — Dashboard, Cattle Herd Registry, 80G Donations & Adoptions, Receipts Register, Fodder & Expenses, Vet Network Camps
- **Cold Storage Provider** (`/coldStorageProvider`) — Facility Dashboard, Chambers & Temperature, Inward & Release Bookings, Rent Ledger & e-NWR Fees
- **Veterinary Doctor / Bank Loan Manager / Crop Insurance Desk** — desk routes still registered (livestock & finance route bundles)

> Explicitly **not active** on the frontend: **Superadmin console** and **Agri Broker** — view files exist in the repo but their routes are not registered in `App.tsx`, and their personas were pulled from v1 (`personas.ts` v2 note).
