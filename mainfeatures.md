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

> **Backend roster note (2026-12-16):** the backend additionally recognizes 11 more persona keys (`broker`, `dairyManager`, `vet`, `fpoManager`, `exporter`, `directBuyer`, `bankManager`, `insuranceProvider`, `coldStorageProvider`, `gaushalaManager`, `nursery` — all live-proven via quick-login). These are **not product personas** and are slated for permanent removal per the spec in [`docs/gapmodule0.md`](docs/gapmodule0.md) §F (Tier-1 untouched; `/v1/broker/*` stays — it is the Agri Vyapari module's API family).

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
- **Courses** (Gurukul Academy catalog — student side)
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

> **App surface notes (2026-12-18 user decisions):** **Agri Market** shows only the "Coming Soon" placeholder — the My Orders / My Wishlist entries, their pages and dev routes were removed. **Courses**: teacher-created courses are auto-published on create so they (and their category) appear in the student Course Catalog immediately; **My Learning** renders My Courses + Saved Courses as stacked blocks, and the My Questions / Ask Question surface was removed; **Agriculture News & Audio** keeps only the Agri News / Videos / Blogs tabs (Live Channels, Expert Talks, Workshops removed 2026-12-18); **Tree Plantation** was removed from the app entirely (tile + page), web unchanged. **Profit & Loss** is persona-aware (2026-12-18): Add Expense fields follow the active persona — farmer: crop picker fed by the farmer's real My Crops (hardcoded fallback removed) saved as a diary expense entry; transporter: trip picker → trip expense; women hub: enterprise line picker → enterprise expense; other personas show a "not available yet" state (no backend expense endpoint exists for them — docs/gapmodule0.md #30). Farmer summary cards + Crop-wise Economics read the diary analytics feed and the Season Report downloads the diary CSV, because the backend `/v1/pnl` store is orphaned (every crop expense id 404s, summary always zero — docs/gapmodule0.md #29). The Break-even Calculator computes locally (price = cost ÷ yield, margin at expected price).

> Transporter exception: My Diary, Ads & Promotions, and Ratings & Reviews are hidden from the transporter's menu (routes still exist for deep links).

### 2.4 Public / Pre-login
- Landing page, Legal pages
- Login / Register
- Public **Milk Bill** view (shared bill link)
- **Track Delivery** page (public tracking-token link)

---

## 3. Persona-Specific Features (active on the frontend)

### 3.1 Farmer / Kisan 🌾
- **Dashboard** (farmer cockpit — overview cards, quick actions, buyers-looking, mandi rates, today's farm action; tappable Persona Profile card → profile screen; "Agronomist Advisory" + "Refresh Cockpit Telemetry" button removed 2026-12-15)
- **My Crops** — crop records + NPK calculator (crop dropdown = your own added crops under "My Crops" + "Other" free-text crop name)
- **AI Crop Plan** — AI-based crop planning
- **AI Doctor** — AI crop doctor
- **Rent Machinery** — equipment rental browsing/booking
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
- **Requirement Requests** — incoming tenant/farmer requests
- **My Connections** — leasing connections
- (Land Verification removed 2026-12-14 — a web routed extra, not a sidebar item)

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
- **My Equipment** — machine registry
- **Equipment Schedule** — availability calendar
- **Booking Requests** — incoming rental requests
- **Progress Status** — job tracking

### 3.6 Milk Vendor / Doodh Vala 🫗
- **Dashboard**
- **Vendor Desk:**
  - **Today's Schedule** — daily delivery run
  - **Clients** management
  - **Bills & Payments**
  - **Milk & Rates** configuration
- **Punch Sheet Desk:**
  - **Punch Sheet** — daily delivery punching
  - **Customer Passbook**
  - **Monthly Billing & Pay**
  - **Delivery Analytics**

### 3.7 Woman Hub 🪔
- **Dashboard**
- **My Business & Management** — home business listing/management
- **Kitchen Garden Planner**
- **Home Enterprise Income** — income tracking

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
- **Dashboard**
- **Academic Studio** — instructor console home
- **Course Builder** — create/edit/publish courses
- **Batches & Questions** — enquiries desk
- Routed instructor tools (active): **Enrollment Requests**, **Students Roster**, **Teacher Chat**, **Batches**, **Assignments**, **Certificates**
- Shared academy surfaces also live: course catalog, My Learning, instructor profiles, course player, course certificate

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
