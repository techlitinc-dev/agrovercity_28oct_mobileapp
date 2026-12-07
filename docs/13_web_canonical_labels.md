# 13. Web Canonical Labels (mandatory labeling reference)

> **Source:** Agrovercity website `http://65.20.92.22:5173` — verbatim from `src/lib/navItems.ts` (`PERSONA_LABELS`, `getNavSections()`, `ECOSYSTEM_ITEMS`) plus page-level labels from each view's source (`FarmerHome.tsx`, `AiCropPlanView.tsx`, `FarmDiaryView.tsx`, …).
> **Rule (mandatory):** the app implements every page, feature, and option with these labels **as-is** — spelling, pluralization, punctuation and bilingual forms included (e.g. `Todays Schedule` has no apostrophe on the web; `Vyapari Requirements` is plural; `Booking Request` is singular). Where a page's in-page heading differs from its sidebar label, both are recorded. Cross-reference: `mainfeatures.md` §3 uses the same labels.
> **Scope (docs/11 §Scope & Parity Policy):** this file covers the labels of everything in app scope (`mainfeatures.md` §1–§3). `mainfeatures.md` §4 appendix surfaces (Nursery, Exporter, Direct Buyer, Gaushala, Cold Storage, Vet/Bank/Insurance desks) are **not implemented in the app** — their labels are omitted here on purpose. Farmer routed extras (Agri Export, Post to Buyers, Coins page) are excluded by product decision (rows marked web-only below).

---

## 1. Persona display labels (`PERSONA_LABELS`, verbatim)

| Persona key | Canonical label | Finalized (mainfeatures §1) |
| :--- | :--- | :--- |
| `farmer` | **Farmer / Kisan** | ✅ |
| `landlord` | **Farm Landlord** | ✅ |
| `transporter` | **Transporter / Gadi** | ✅ |
| `seller` | **Agri Vyapari** | ✅ |
| `equipmentOwner` | **Equipment Owner** | ✅ |
| `womenHub` | **Woman Hub** | ✅ |
| `agriMarketSeller` | **Agri Market Seller** | ✅ |
| `milkSeller` | **Milk Vendor / Doodh Vala** | ✅ |
| `instructor` | **Gurukul Instructor** | ✅ |
| `broker` | Agri Broker / Dalal | ⛔ pulled from v1 |
| `dairyManager` | Dudh Dairy Manager | ⛔ not finalized |
| `vet` | Veterinary Doctor | ⛔ desk route only |
| `fpoManager` | FPO / Cooperative Leader | ⛔ not finalized |
| `exporter` | Agri Exporter | ⛔ routed extra |
| `directBuyer` | Industrial / Direct Buyer | ⛔ routed extra |
| `bankManager` | Bank Loan Manager | ⛔ desk route only |
| `insuranceProvider` | Crop Insurance Desk | ⛔ desk route only |
| `coldStorageProvider` | Cold Storage Owner | ⛔ routed extra |
| `gaushalaManager` | Gaushala & Sanctuary | ⛔ routed extra |
| `nursery` | Plant Nursery | ⛔ routed extra |
| `superadmin` | Superadmin Platform Ops | ⛔ not on frontend |

## 2. Farmer menu (sidebar, verbatim — `Farmer Menu` section)

| Route | Canonical label |
| :--- | :--- |
| `/farmer` | **Dashboard** |
| `/farmer/crops` | **My Crops / माझी पिके** |
| `/farmer/crop-plan` | **AI Crop Plan / पीक नियोजन** |
| `/farmer/crop-doctor` | **AI Doctor** |
| `/farmer/equipment` | **Rent Machinery** |
| `/farmer/lots` | **My Produce / माझे उत्पादन** |
| `/farmer/demands` | **Vyapari Requirements / व्यापारी मागण्या** |
| `/farmer/land` | **Rent Land** |
| `/farmer/connections` | **My Connections / माझे संपर्क** |
| `/farmer/mandi` | **Mandi Prices / बाजारभाव** |
| `/farmer/transport` | **Book Vehicle** |

### 2a. Farmer Dashboard page-level labels (`/farmer` — `FarmerHome.tsx`)

- Overview cards: **Active Lots** (value "My Lots" · "Post & manage produce listings") · **Mandi Rates** (value "N Commodities" or "Mandi" · "Vyapari buying rates · tap for government prices") · **Booked Transport** (value "Book a Vehicle" · "Post demand & compare transporter offers") · **Coins & Rewards** (coin balance · "Redeemable on Agri Market")
- Quick actions: **AI Crop Doctor** ("Scan leaf & disease") · **Post Crop Lot** ("Sell direct to buyer") · **Book a Vehicle** ("Demand & transporter applications") · **Rent Yantra** ("Tractor & rotavator") · **Farm Diary** ("P&L & cashbook")
- Sections: **Buyers Are Looking For Your Crops** · **Nearby Mandi Live Rates** ("Full Analytics →", "Fetching live rates…", "Live rates unavailable right now. Try again in a few minutes.") · **Today's Farm Action** ("N/M Done", "No pending tasks. You are all caught up!") · **Agronomist Advisory** ("No advisory available right now.")

### 2b. Farmer page tab/section labels (in-page, verbatim)

| Page (route) | Tabs / key sections |
| :--- | :--- |
| My Crops (`/farmer/crops`) | **My Crops** · **NPK Calculator** ("Fertiliser Recommendation (NPK)") |
| AI Crop Plan (`/farmer/crop-plan`) | **Plan My Season** · **My AI Plans** ("Generate AI Crop Plan", "Confirm Plan", "Update stage in My Crops") |
| AI Doctor (`/farmer/crop-doctor`) | 3 steps — **What do you want to check? / क्या जांचना है?** (Leaf Disease · Insect / Pest · Nutrient Deficiency · Weed · Full Checkup) → **Add a clear photo / फोटो लें** (Take Photo / Upload File, JPEG/PNG ≤ 5 MB) → **Which crop? / कौन सी फसल?** (quick chips + ✏️ Others / अन्य) → **Diagnose / निदान करें**; "Doctor Desk Ready" empty state; Treatment Plan tabs (All / Biological / Chemical / Organic); **Recent Field Scans** ("AI Crop Doctor" as in-page heading) |
| Rent Machinery (`/farmer/equipment`) | **Find Equipment** · **My Requests (N)** — toolbar: "Search machine or type…", All types, Any operator option (With/Without operator), District / area, mm/dd/yyyy date, sort (Latest / Rate: low → high / Rate: high → low / Next available); cards: Verified Owner, "location · by owner", ₹N/acre\|/hr, Operator row, Next Available ("Ask owner"), View Details + **Request Equipment**; request chips: All · Pending · Accepted / Upcoming · Completed · Declined / Cancelled ("No requests yet — find equipment and send one.") |
| My Produce (`/farmer/lots`) | lot list + **Post New Produce Lot** ("List your harvested crop — buyers contact you directly as soon as you post"; Crop search · Variety · Quantity (q) · Quality Grade (Grade A (Export/Premium) / B (Standard) / C (Commercial) / Ungraded (Field run)) · Expected Price (₹/q) · Village / Taluka · Harvest Date · Pickup Location / Gate · Produce Photo "Upload Photo" · **Post Produce Lot**; edit mode: "Edit Produce Lot" / "Save Lot Changes") + per-lot **Book Transport** (`?bookTransport=true` pick mode: 'Pick a lot and tap "Book Transport" — the transport form opens with crop, quantity and pickup village prefilled.' + Exit) + **Buyer Leads (N)** ('Buyers who tapped "Contact Farmer" on your lots…'; chips All / submitted / contacted / dealDone; Call buyer / WhatsApp buyer / Chat with buyer / Mark Contacted / Mark Sold → "Confirm — Lot Sold"; "No buyer leads yet. They will appear here when buyers contact you about your lots.") |
| Vyapari Requirements (`/farmer/demands`) | **Matches your crops** · **All requirements** · **My Applications (N)** — toolbar: Crop, District, "One-time + recurring" (One-time only / Recurring only), Min q, Max q, mm/dd/yyyy supply date; applications: **Browse requirements**, chips All / Submitted / Contacted / Deal completed / Closed ("No applications here yet. Browse requirements and apply with your quote.") |
| Rent Land (`/farmer/land`) | **Find Farm Land** · **My Land Requests (N)** — toolbar: District / taluka, Min acres, Max rent ₹, mm/dd/yyyy (available from), Irrigated or rainfed, sort (Latest / Rent: low → high / Rent: high → low / Area / Availability date); cards: Verified Landlord (+ Land Docs Verified), "N acres · village", "location · by landlord", ₹N /acre/year, Water, Available From ("Ask landlord"), "… · Lease duration flexible", View Details + **Send Interest**; KYC banner "Complete identity verification (KYC) to send interest requests."; requests: chips All · Pending · Contacted · Deal Completed · Declined / Withdrawn + **Create Request** ("Create Land Request" → "Post Land Request"; "No requests yet — find land and send interest."); outcome dialog "Update Lease Outcome" (Still in contact / Lease completed offline / Did not happen / Withdrawn), Rate landlord, Report an Issue |
| My Connections (`/farmer/connections`) | merged lead list (received + sent; a connection IS a lead) — cards: name + Verified + status chip (Submitted / In contact / Deal completed / Did not happen / Withdrawn / Rejected), "Crop — Lot · variety / Requirement · variety · N q · ₹/q", Call / WhatsApp / Chat, **Update Outcome** ("Final rate (₹/q, optional)", Save Outcome); **Farm Land / जमीन भाडे** section ("Responded to your request"; hidden when empty); KYC banner "Complete your identity verification (KYC) to contact the other party or post new listings."; empty state "No connections yet. Post a produce lot or apply to a buyer requirement to start connecting." |
| Mandi Prices (`/farmer/mandi`) | **Prices** (count) · **My Alerts** (count) — meta strip (Reported · District · Source "Government open data" · Records "N · HH:MM" · Refresh), District + **Apply**, "Search commodity… / पीक शोधा", **All mandis / All varieties / All grades**, **Sort by** (Highest modal price …), Watchlist toggle, Clear filters; **My Price Alerts / माझे अलर्ट** ("Get notified when a reported mandi rate crosses your target.", **New Alert** → "Create Mandi Price Alert" / "Set Price Alert", HIT badge) |
| Book Vehicle (`/farmer/transport`) | 3 option cards — **Post a Transport Requirement** ("Tell transporters what you need — eligible ones quote their fare and you accept the best.") · **Book for a Produce Lot** ("Start from one of your lots — crop, quantity and pickup village are prefilled automatically.") · **Request a Specific Transporter** ("Browse verified vehicles and send a direct request — they accept or decline."); **My Transport Trips (N)** chips All/Ongoing/Upcoming/Previous/Cancelled ("No trips yet. Post a vehicle demand — a confirmed trip appears here once you accept a transporter."); **My Posted Requirements (N)** ("Transporters with a free vehicle on your pickup date apply with their fare — you accept one and both sides get phone & WhatsApp."); **My Load Templates (N)** ("Saved repeat routes — repost one to the transporter board in a single tap."); demand form: Pickup Location · Drop Location · Crop / Commodity · Quantity (q) · Packaging (Gunny Bags…) · Preferred Vehicle ("No vehicle types on the rate card") · Pickup Date · Pickup Time · Target Fare (₹, optional) · Urgent ("Pin to the top of the transporter board") · Notes ("Loading help needed, tarpaulin required…") · "Direct-connect terms (required)." → **Post Requirement to Transporters**; booking detail at `/farmer/transport/:id` |
| Farm Diary (`/farmer/diary`) | "Profit & Loss" summary (Total Crop Income / Total Farm Expenses / Net Farm Profit (P&L)) · **Add Diary Entry** · "Recent Diary Entries" (sidebar label: **My Diary**; cockpit quick action: **Farm Diary**) |
| Agri Export (`/farmer/export`) | **Opportunities** · **Applications** · **Connections** · **Readiness** (web-only — not implemented in the app) |
| Coins (`/farmer/coins`) | wallet · tier progress · streak · rewards · ledger (sidebar label: **Coins & Rewards**) — web-only page; the app shows the balance as a display-only cockpit card |

## 3. Farm Landlord menu (`Farmland Leasing`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/landlord` | **Dashboard** |
| `/landlord/listings` | **Post Land Request** |
| `/landlord/requests` | **Requirement Requests** |
| `/landlord/connections` | **My Connections** |

## 4. Transporter menu (`Logistics Desk`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/transporter` | **Dashboard** (cockpit tabs: **Load Board** · **Live Trips** · **Bilty** · **Trip P&L**; trip detail `/transporter/trips/:id`) |
| `/transporter/fleet` | **Vehicles and Drivers** |
| `/transporter/inbox` | **Booking Requests** |
| `/transporter/connections` | **My Connections** |

## 5. Agri Vyapari menu (`Vyapari Trade`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/seller` | **Dashboard** |
| `/seller/lots` | **Find Produce** |
| `/seller/demands` | **Post Requirement** |
| `/seller/connections` | **My Connections** |
| `/seller/rates` | **Mandi Prices** |

## 6. Equipment Owner menu (`Equipment Service`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/equipment` | **Dashboard** |
| `/equipment/machines` | **My Equipment** |
| `/equipment/availability` | **Equipment Schedule** |
| `/equipment/requests` | **Booking Request** (singular, as-is) |
| `/equipment/jobs` | **Progress Status** |

## 7. Milk Vendor menu (`Milk Vendor (Doodhwala)`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/milkSeller/dashboard` | **Dashboard** |
| `/milkSeller/vendor` | **Todays Schedule** (no apostrophe, as-is) |
| `/milkSeller/vendor/clients` | **Clients** |
| `/milkSeller/vendor/bills` | **Bills & Payments** |
| `/milkSeller/vendor/rates` | **Milk and Rates** |
| `/milkSeller/punch` | **Punch Sheet** |
| `/milkSeller/clients` | **Customer Passbook** |
| `/milkSeller/bills` | **Monthly Billing and Pay** |
| `/milkSeller/analytics` | **Delivery Analytics** |

## 8. Woman Hub menu (`Woman Hub`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/womenHub` | **Dashboard** |
| `/womenHub/businesses` | **My Business & Management** |
| `/womenHub/garden` | **Kitchen Garden Planner** |
| `/womenHub/enterprise` | **Home Enterprise Income** |

## 9. Agri Market Seller menu (`Agri Market Seller`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/agriMarketSeller` | **Dashboard** |
| `/agriMarketSeller/shop` | **Shop Profile** |
| `/agriMarketSeller/products` | **My Products** |
| `/agriMarketSeller/stock` | **Stock Management** |
| `/agriMarketSeller/orders` | **Orders Received** |
| `/agriMarketSeller/enquiries` | **Enquiry Management** |
| `/agriMarketSeller/quotations` | **Quotation Management** |
| `/agriMarketSeller/coupons` | **Offers & Discounts** |

## 10. Gurukul Instructor menu (`Gurukul Studio`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/instructor/dashboard` | **Dashboard** |
| `/instructor/home` | **Academic Studio** |
| `/instructor/courses` | **Course Builder** |
| `/instructor/enquiries` | **Batches & Questions** |

## 11. Agri Exporter menu (`Global Export Hub`, verbatim — routed extra)

| Route | Canonical label |
| :--- | :--- |
| `/exporter` | **Home** |
| `/exporter/rfqs?new=1` | **Post Export Requirement** |
| `/exporter/rfqs` | **My Export Requirements** |
| `/exporter/applications` | **Applications Received** |
| `/exporter/connections` | **My Connections** |

## 12. Industrial / Direct Buyer menu (`Industrial Sourcing`, verbatim — routed extra)

| Route | Canonical label |
| :--- | :--- |
| `/directbuyer` | **Home / Dashboard** |
| `/directbuyer/requirements/new` | **Post Requirement** |
| `/directbuyer/requirements` | **My Requirements** |
| `/directbuyer/applications` | **Applications Received** |
| `/directbuyer/suppliers` | **My Suppliers** |

## 13. Gaushala & Cold Storage menus (routed extras, verbatim)

**Gaushala Sanctuary:** Gaushala Dashboard · Cattle Herd Registry · 80G Donations & Adoptions · Receipts Register · Fodder & Expenses · Vet Network Camps

**Post-Harvest Warehousing (Cold Storage Owner):** Facility Dashboard · Chambers & Temperature · Inward & Release Bookings · Rent Ledger & e-NWR Fees

## 14. Plant Nursery menus (routed extra, verbatim)

**Nursery Operations:** Nursery Cockpit · My Plants / Inventory · Batches & Stock In/Out · Orders Received · Reviews & Ratings
**Growth & Business:** Offers & Discounts · Earnings & Payouts · AI Analysis · Nursery Care Diary · Ad Manager · Finance CEO (P&L)
**Ecosystem & Utilities:** E-Market Shopping · Chatbot Support · Gyansetu Learning · Agri News Feed · Coin Rewards Wallet · Invite & Earn · Tree Plantation · My Land Records (7/12)

## 15. Ecosystem Hubs (shared, `ECOSYSTEM_ITEMS` verbatim — farmer sidebar section 2)

| Route | Canonical label |
| :--- | :--- |
| `/ai-analysis` | **AI Analysis** |
| `/community/scan` | **AI Crop Scanner** |
| `/mall` | **Agri Market** |
| `/academy` | **Courses** |
| `/academy/my-learning` | **My Learning** — sub-sections: **My Courses** · **Saved Courses** · **My Questions** · **Chat with Instructor** |
| `/community/news` | **Agriculture News & Audio** |
| `/farmer/schemes` | **Government Schemes** |
| `/farmer/water` | **Climate** |
| `/farmer/712` | **My Land Records (7/12)** |
| `/farmer/diary` | **My Diary** |
| `/community/trees` | **Tree Plantation** |
| `/ads` | **Ads & Promotions** |
| `/farmer/pnl` | **Profit & Loss** |
| `/community/coins` | **Coins & Rewards** |
| `/ratings` | **Ratings & Reviews** |
| `/saved` | **Saved & Following** |
| `/farmer/referrals` | **Invite & Earn** |
| `/farmer/mandi` | **Mandi Prices / बाजारभाव** (also listed in ecosystem order) |

---

## Known app-vs-web label gaps (to fix in the app per this reference)

| App today | Canonical (use this) | Where | Status |
| :--- | :--- | :--- | :--- |
| AI Crop Doctor (tile/page title) | **AI Doctor** (sidebar); "AI Crop Doctor" kept as in-page heading / cockpit quick action | farmer menu | ✅ fixed — tile "AI Doctor", page title keeps "AI Crop Doctor" |
| My Products (Sell Produce Lots) | **My Produce / माझे उत्पादन** | farmer menu | ✅ fixed — tile + page title aligned |
| Vyapari Requirement | **Vyapari Requirements / व्यापारी मागण्या** | farmer tile | ✅ fixed — tile + page title aligned |
| Live Mandi Prices | **Mandi Prices / बाजारभाव** | farmer tile | ✅ fixed — tile + page title aligned |
| Farm Diary (page title) | **My Diary** (sidebar) / **Farm Diary** (cockpit quick action) | ecosystem + cockpit | ✅ fixed — page title "My Diary", quick action stays "Farm Diary" |
| Farmer Cockpit | **Dashboard** (sidebar); cockpit page heading is fine in-page | farmer menu | ✅ fixed — tile "Dashboard", page heading "Farmer Cockpit" |
| Kisan Coins (tile/page title) | **Coins & Rewards** (sidebar for `/farmer/coins`) | farmer menu | ✅ fixed — tile + page title aligned |
| Rent Land tabs: Browse Land / My Needs / My Leases | **Find Farm Land** · **My Land Requests (N)** | `/farmer/land` page | ✅ fixed — page rebuilt to the web tabs + flows (Send Interest, Create Request, outcome/rate/report); old My Leases + Pay Rent removed |
| My Connections: Trade Partners (deals) / Sent / Received tabs + Following | **merged lead list** (received + sent, a connection IS a lead) + Update Outcome + **Farm Land / जमीन भाडे** section | `/farmer/connections` page | ✅ fixed — page rebuilt to the web lead logic; deals-partners and following sections removed |
| Book Vehicle: single booking form + My Bookings | 3 option cards (**Post a Transport Requirement** / **Book for a Produce Lot** / **Request a Specific Transporter**) + **My Transport Trips (N)** + **My Posted Requirements (N)** + **My Load Templates (N)** | `/farmer/transport` page | ✅ fixed — page rebuilt to the web hub incl. live load post/cancel, accept-bid MPIN flow, directory sheet; old fare-estimate form removed |
| All Tools menu: old tile labels (Shopping Mall, News & audio, Advertiesment, AI Analytics, AI scanner, Climate & Water, Kisan Coins, Refer & Earn, Govt Schemes, 7/12 Land Records, Diary, Tree Plantation Hub) + Women Hub tile + one generic modal for all | **ECOSYSTEM_ITEMS verbatim** (Agri Market · Courses · Agriculture News & Audio · Tree Plantation · Coins & Rewards · Invite & Earn · Government Schemes · My Land Records (7/12) · Profit & Loss · My Diary · Ads & Promotions · AI Analysis · AI Crop Scanner · Climate) — no Women Hub tile | All Tools menu | ✅ fixed — all 16 hubs are dedicated web-parity pages under `lib/screens/ecosystem/` (4 test batches); Women Hub tile removed (persona, not a hub) |
| Ratings / Saved / Refer profile screens (list-style) | **Ratings & Reviews** center (Pending/Received/Given + reply), **Saved & Following** (4 tabs), **Invite & Earn** (stats + banner + invites) | `/ratings`, `/saved`, `/farmer/referrals` | ✅ fixed — replaced by `RatingsCenterPage` / `SavedFollowingPage` / `InviteEarnPage`; profile rows + routes repointed |
| Woman Hub: 12-tile stub menu (demand board, orders, store, chat… "Coming Soon") | **Dashboard · My Business & Management · Kitchen Garden Planner · Home Enterprise Income** (exactly 4, `mainfeatures.md` §3.7) | womenShg persona landing | ✅ fixed — 4 dedicated web-parity pages under `lib/screens/woman_hub/` (live CRUD); out-of-scope stubs removed |
| `agriMarketSeller` missing from the app roster | **Agri Market Seller** persona + 12-tile menu (Dashboard · Shop Profile · My Products · Stock Management · Orders Received · Enquiry Management · Quotation Management · Offers & Discounts + routed extras Earnings · Reviews · Reports · Insights) | persona roster + `/agriMarketSeller*` | ✅ fixed — persona added to the roster; 12 dedicated web-parity pages under `lib/screens/agri_market_seller/` (live CRUD) |
| Today's Schedule | **Todays Schedule** (as-is) | milk vendor | ⬜ open (module not started) |
| Booking Requests (equipment) | **Booking Request** (singular) | equipment owner | ⬜ open (module not started) |
