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

> **App roster note (2026-12-10, user decision):** the app ships a **single** vyapari persona titled **"Vyapari"** (`seller` key; Marathi "व्यापारी (Vyapari)") — the duplicate `vyapari`-keyed "Agri Vyapari" option (server-dropped alias, gapmodule0 gap #2) was removed. The website `PERSONA_LABELS` string above remains "Agri Vyapari"; the app deliberately renders "Vyapari". Server `broker` echoes map back to `seller` via `ApiService.appPersonaKey`.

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
- Sections: **Buyers Are Looking For Your Crops** · **Nearby Mandi Live Rates** ("Full Analytics →", "Fetching live rates…", "Live rates unavailable right now. Try again in a few minutes.") · **Today's Farm Action** ("N/M Done", "No pending tasks. You are all caught up!") · ~~**Agronomist Advisory**~~ (web still ships this section; **removed from the app dashboard 2026-12-15** by product decision, together with the bottom "Refresh Cockpit Telemetry" button — page refresh remains via the app-bar refresh icon)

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

> **App note (2026-12-14):** **Land Verification was removed** from the app — on the web `LandlordVerificationView` is only a routed extra (`/landlord/verification`), not a sidebar item, and the user asked to drop it. The app page, landing tile + See-all entry, `persona_menu.dart` item, router mapping, the `/landlord-verification` dev route and the exclusively-used `submitLandDocuments`/`verifyLandDocuments` API methods (old L11/L12) were deleted with it. The **Add Land** form inside Post Land Request was rebuilt to the web sheet (Village*/District*/Taluka/State/Area(acres)*/Water Type*(Irrigated|Rainfed)/Expected Rent(₹)*/Rent Unit*(Per acre|Total per year)/Available From*/Survey-Gat No.(private)/Water Source/Soil/Min-Max Duration/Permitted Crops/Farm Land Photo(optional)/Notes → **List Land** → `POST /v1/land/listings`).

## 4. Transporter menu (`Logistics Desk`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/transporter` | **Dashboard** (cockpit tabs: **Load Board (Auction)** · **Active Trips** · **Bilty Generator** · **Trip P&L**; trip detail `/transporter/trips/:id`) |
| `/transporter/fleet` | **Vehicles and Drivers** |
| `/transporter/inbox` | **Booking Requests** |
| `/transporter/connections` | **My Connections** |

### 4a. Transporter page labels (in-page, verbatim — `TransporterHome.tsx`, `JobInboxView.tsx`; app parity rebuild 2026-12-14)

- Dashboard (`/transporter`) Load Board (Auction) tab: stat cards **Trips Completed** · **Gross Revenue** · **Platform Commission** (₹0) · **Est. Net Profit** (client-side from completed bookings — `/analytics` is 402 on the free plan) · **Trip Calendar — Next 7 Days** (**Renew in Fleet →**; empty "No trips scheduled") · **Fare Estimate** (vehicle-type select from `GET /transport/vehicles` — empty catalog: "No vehicle types on the rate card" · Distance (km) · **Estimate Fare** → `POST /transport/fare-estimate` → "Total" + base/distance/labour/toll breakdown) · **Fare Trends** (`GET /transport/fare-trends`; empty "No fare trend data for your routes yet.") · **Live Freight Load Board (Auction Bids)** (loads with Target Fare; bid dialog "Your Quoted Fare (₹)" · "Vehicle (must be free on the pickup date)" · "Note to farmer (optional)" · direct-connect terms + MPIN)
- Active Trips tab: **My Trips & Bookings** (active bookings, "Open Trip") · Bilty Generator tab: delivered/completed trips only (empty "No delivered/completed trips available for bilty generation.") · Trip P&L tab: the 4 stat cards + **Completed Trips — Fare Record** ("Fare collected directly from the farmer · platform fee ₹0")
- Booking Requests (`/transporter/inbox`): **Farmer Booking Requests (N)** · filter bar: **Crop** (text) · **Pickup contains** · **Drop contains** · **All vehicle types** (catalog select; "Any suitable vehicle") · date (mm/dd/yyyy) · **Urgent only** checkbox · **Filter** / **Reset** (client-side) · empty trio: "No farmer booking requests match these filters right now." + "Inbox zero" + "New booking requests from farmers will appear here for accept/reject." · cards: Urgent / **Direct request** chips, route + pickup, "Chat unlocks after you accept", **Reject** / **Accept Job** (web accept flow: vehicle select → MPIN → "Accept & Assign Vehicle"; the app uses its accept sheet + the existing offer/MPIN surfaces) · **Load Templates** ("Save a regular lane once and re-post it as a fresh load in one tap." + **New Template** form: Template name · Pickup · Drop · Crop (optional) · Weight (quintals) · Usual fare (₹) · Vehicle type · Packaging (default Gunny Bags) · Notes (optional) · **Save Template**; cards one-tap repeat → `POST /transport/load-templates/{id}/repeat` + delete)

## 5. Agri Vyapari menu (`Vyapari Trade`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/seller` | **Dashboard** |
| `/seller/lots` | **Find Produce** |
| `/seller/demands` | **Post Requirement** |
| `/seller/connections` | **My Connections** |
| `/seller/rates` | **Mandi Prices** |

### 5a. Agri Vyapari page labels (in-page, verbatim — `SellerHome.tsx`, `SellerLotDiscoveryView.tsx`, `SellerDemandsManager.tsx`; app parity rebuild 2026-12-14)

- Dashboard (`/seller`): header "Namaste{, name} — Agri Vyapari" + **Refresh** (app: pull-to-refresh) · quick actions **Find Produce** / **Post Requirement** (web-only — the app dashboard renders **only** the three sections below per user decision "remove the others all"; the KYC "Verify Now" banner is also web-only, see docs/07) · stat cards **New Applications** (leads `source=demand` `status=submitted`) / **Active Requirements** (demands `status=open`) · section **Recent Connections** + **View All →** → `/seller/connections` — rows "Farmer · lotCrop|demandCrop" + status chip; empty "No connections yet. Find produce or post a requirement to start connecting with farmers." · loading "Loading…"
- Find Produce (`/seller/lots`): crop chips **All, Soybean, Onion, Wheat, Cotton, Maize, Tomato, Turmeric, Chilli** (→ `?crop=`) · **District / state** filter field (→ `?state=`) · sort dropdown **Latest first** / **Price: low → high** / **Price: high → low** / **Quantity: high → low** (web-only, not in the app) · **Reset Filters** · lot cards: crop · variety, "Grade X", "qty q", "₹/q expected", village/"pickup at farm", status **Ready for pickup**/**Available** · empty **No Produce Lots Found** · per-lot **Contact Farmer** sheet (terms checkbox "I have read and accept the direct-connect terms." + 4-digit MPIN → **Accept & Show Contact** → "Contact unlocked — call, WhatsApp or chat with the farmer directly."; the app keeps its lot-detail + Place Offer flow instead — gapmodule0) · app extra: **Other** chip (lots outside the 8 named crops, client-side — user's ask, no web equivalent)
- Post Requirement (`/seller/demands`): section **Open Requirements (N)** + **Closed (N)** (app sections; the app order mirrors this) · **New Requirement** button → sheet **Post a Requirement** — helper "Farmers near your delivery area see it and apply with their quantity and price." · fields **Crop \*** ("e.g. Soybean, Onion") · **Variety** (**Any / optional** + crop varieties + **Other (type your own)**) · **Quantity (q) \*** ("20") · **Max Price (₹/q)** · **Grade** (**A** default / **B** / **C**) · **Delivery / Pickup Area \*** ("e.g. Nashik APMC") · **Needed By** (mm/dd/yyyy) · **Quality Notes / Message** ("Optional — moisture, packaging, cleaning…") · footer "No advance, no escrow, no platform payment — you and the farmer settle everything directly." · submit **Post Requirement** · notices "Requirement posted — farmers can now apply." / "Requirement closed — applicants are notified." · per-row actions **Edit** (web-only) / **Close Requirement** (app ships Close; Edit + the applicant **Contact Farmer** MPIN unlock are web-only — gapmodule0)

## 6. Equipment Owner menu (`Equipment Service`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/equipment` | **Dashboard** |
| `/equipment/machines` | **My Equipment** |
| `/equipment/availability` | **Equipment Schedule** |
| `/equipment/requests` | **Booking Request** (singular, as-is) |
| `/equipment/jobs` | **Progress Status** |

### 6a. Equipment Owner page labels (in-page, verbatim — `EquipmentOwnerHome.tsx`, `EquipmentRequestsView.tsx`, `EquipmentJobsView.tsx`, `EquipmentMachinesView.tsx`)

- My Equipment (`/equipment/machines`): **Add Equipment** form (ModalSheet) — **Equipment Name \*** · **Type \*** (free text + suggestions datalist derived from the browse list) · **District / Operating Area \*** · **Operator Option \*** (**Without operator** default / **With operator** / **Operator optional**) · **Rate (₹) \*** · **Pricing Unit \*** (**Per hour** default / **Per acre** / **Per day**) · **Per-Day Rate (₹)** (per-day only) · **Capacity / Spec** (placeholder "e.g. 45 HP") · **Min Booking Qty** · **Fuel included** (checkbox) · **Travel charge (optional)** (placeholder) · **Photo** → **Upload Photo** / **Uploading…** · **Notes** · submit **List Equipment**; notice "Equipment listed — it appears after the document review." / "Equipment updated."; KYC gate "Complete your identity verification (KYC) to list equipment — see Profile & Verification."; empty "No equipment listed yet" / "Add your first machine to start receiving farmer requests."
- Dashboard (`/equipment`): KYC banner ("Identity verified — farmers see the verified badge on your listings." / "Complete identity verification (KYC) to list equipment and accept requests." + **Verify Now**) · action cards **Add Equipment** ("List a machine with pricing, operator option and photos.", footer "My Equipment →") and **View Requests** ("N pending — A bookings · B equipment requests — accept with your MPIN to share contacts.", footer "Booking Requests →") · tiles **Pending Requests** · **Upcoming Jobs** · **Machines** · section ** Availability Summary** (CalendarDays) + **View Calendar →** · counts **Verified machines** / **Documents under review** (fleet `docStatus` split) · pending strip: "N farmer equipment request(s) waiting for your quote" + pill **Quote**, per-row "farmer · equipment" + "date slotName · createdAt" + pill **Review**, **View All →**, empty "No pending requests right now.", loading "Loading…" · **no maintenance section, no TDS row**
- Booking Request (`/equipment/requests`): section **Farmers Looking for Machines** ("N open") — loading "Scanning farmer requests…", empty "No open farmer requests right now — they appear here when a farmer posts the machine they need."; demand cards: machineType, chip "budget ₹N/hr", farmer (userName) · "dateFrom → dateTo" · "N acres" · village, quoted notes, button " Quote Your Rate" → dialog **Quote Your Rate** (Your Rate (₹/hr) · Message · **Available From** · **Available Until**, note "The farmer is notified with your rate and availability — they contact you directly.") → **Send Quote**, notice "Quote sent — the farmer is notified." · section **Booking Requests** — loading "Loading requests…", empty "No pending requests" / "New farmer requests appear here."; request cards with **Requested** label, approve MPIN confirm ("Enter your MPIN to confirm it's you"), decline reason dialog ("Reason (optional but helpful)" → **Confirm Decline**)
- Progress Status (`/equipment/jobs`): ** Refresh** button (RefreshCw spins while loading) · tabs **Upcoming** / **Completed** — loading "Loading jobs…", empty "No upcoming jobs" / "Accepted requests appear here." · "No completed jobs yet" / "Completed work appears here."; job cards: farmerName + Verified Farmer badge + StatusBadge ("booked" renders as "accepted"), "equipmentName · workType · workQuantity workUnit", "date · slotName · listed ₹N (indicative)", actions per status: " Start Work" (booked/accepted → execution `work_started`, notice "Work started."), " Complete Work" (in_progress → `completed`), " Rate farmer" (completed → stars + review, notice "Work marked completed — rate the farmer." / "Thanks! Your rating was recorded."), " Report" (ReportIssueModal → "Issue reported — moderation will review it.")

> **App note (2026-12-21, user decision — canonical labels kept verbatim; All Services app additions/removals):** All Services shows the 5 canonical tiles above plus **My Chat** (`EquipmentChatPage` — 1:1 owner↔farmer chat rooms & booking negotiations via `/v1/chat/rooms` and booking `chatRoomId`). The app's former **`Maintenance & TDS`** tile (with its `Pro` subscription badge) is **removed from All Services** (user request; the TDS summary row inside **Progress Status** is retained). **Booking Request** Accept opens the website's **Accept & Connect Directly** dialog (direct-connect terms + 4-digit MPIN → **Farmer Contact Unlocked** with Call / WhatsApp / Chat); only still-pending requests show Approve. **Equipment Schedule** adds manual **Set Availability** date/time batches (Available / Unavailable / Pause). **Add Equipment** Rate starts empty (no 600 prefill).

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

> **App note (2026-12-21, user decision — canonical header labels kept verbatim; outer desk tab pills removed in app):** On the web, `/milkSeller/{punch,clients,bills,analytics}` render one shared 4-tab `MilkSellerDesk` (**Clients / Deliveries / Bills / Analytics**). In the app, **Punch Sheet**, **Customer Passbook**, **Monthly Billing and Pay**, and **Delivery Analytics** are standalone pages whose headers keep the canonical labels above; the outer **Clients / Deliveries / Bills / Analytics** tab strip is removed — so **Delivery Analytics** shows no `Analytics` tab pill, **Monthly Billing and Pay** shows no `Bills` tab pill, and **Punch Sheet** shows no `Deliveries` outer tab pill (Punch Sheet keeps only its inner aligned **Day punch / Entries** segmented switch). All Services **Clients** and **Bills & Payments** keep their canonical header labels and now use the same `/v1/milk-seller/*` client/delivery/bill store as Punch Sheet (`gapmodule0.md` #45, #52).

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

> **App note (2026-12-14):** **Earnings / Reviews / Reports / Insights were removed** from the app — on the web they exist only as unlinked routes (`/agriMarketSeller/{earnings,reviews,reports,insights}`), never sidebar items. The app page files, landing tiles + See-all entries, `persona_menu.dart` items, router mappings, `/ams-*` dev routes and the exclusively-used AMS9-AMS12 API methods (`getAmsEarnings`, `getAmsReviews`, `respondAmsReview`, `getAmsSalesReport`, `getAmsInsights`) were deleted with them. The app now mirrors this 8-item menu exactly.

## 10. Gurukul Instructor menu (`Gurukul Studio`, verbatim)

| Route | Canonical label |
| :--- | :--- |
| `/instructor/dashboard` | **Dashboard** |
| `/instructor/home` | **Academic Studio** |
| `/instructor/courses` | **Course Builder** |
| `/instructor/enquiries` | **Batches & Questions** |

> **App note (2026-12-21, user decision — app surface differs from web labels where noted; web table above stays verbatim):**
> - **All Services layout (updated 2026-12-21 follow-up 2 — Batches & Questions removed from All Services):** 4 cards in 3 columns (3 in row 1, 1 in row 2) — **Dashboard · Academic Studio · Course Builder** in row 1, and **`Student Chat`** in row 2 (chat window between gurukul instructor / Teacher persona — switcher label `Teacher`, key `instructor` — and other user/student personas). All 4 cards share identical size/shape. **`Batches & Questions` is removed from All Services, See-all, `persona_menu.dart`, and `instructor_router.dart`** per user request; Studio **`Questions Desk`**, Dashboard Go-to **`Questions Desk`**, and router `'Student Chat'`/`'Chat'`/`'Messages'`/`'Teacher Chat'` remain and open **`StudentChatDeskPage`**. Header `Student chat` shortcut icons open chat from Studio, Builder, Dashboard, Roster, Enrollment Requests and Certificates. **Enrollment Requests** page in app loads **`/v1/instructor/enrollment-requests`** with Chat / Call / WhatsApp / Grant Course Access / Dismiss.
> - **Questions Desk / Student Chat:** opens **`StudentChatDeskPage`** (1:1 student doubt chat with name filter — uses existing `chatRoomId` from `/v1/teachers/chat/rooms` or contact rows directly, else `POST /v1/teachers/chat/open {studentId}` / `POST /v1/courses/{id}/chat`, surfacing real server errors). Old course Q&A list/answer composer, **Batches tab and New Batch** are **removed from the app**.
> - **Live Sessions** and **Assignments** are **removed from the app completely** (Studio Console Modules, router `'Live Sessions'`/`'Batches'`/`'Assignments'`, `/instructor-assignments` dev route, Dashboard Go-to, page classes). Studio Console Modules in app are **Enrollment Requests · Course Learners · Questions Desk · Certificates**.
> - **Top `Create Course` and `Learner view` buttons** are removed from app **Academic Studio** and **Course Builder** (compact icon-only `+` `tooltip: 'Add course'` in `My Courses` header opens Create Course sheet; `'Create Course'` label is still used inside the sheet itself).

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
| `/academy/my-learning` | **My Learning** — sub-sections: **My Courses** · **Saved Courses** · **My Questions** · **Chat with Instructor** (app 2026-12-18, user decision: **My Courses + Saved Courses render as stacked blocks, no sub-tabs; My Questions and Ask Question removed** from the app) |
| `/community/news` | **Agriculture News & Audio** |
| `/farmer/schemes` | **Government Schemes** |
| `/farmer/water` | **Climate** |
| `/farmer/712` | **My Land Records (7/12)** |
| `/farmer/diary` | **My Diary** |
| `/community/trees` | **Tree Plantation** (app 2026-12-18: **removed from the app entirely** — user decision; web unchanged) |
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
| All Tools menu: old tile labels (Shopping Mall, News & audio, Advertiesment, AI Analytics, AI scanner, Climate & Water, Kisan Coins, Refer & Earn, Govt Schemes, 7/12 Land Records, Diary, Tree Plantation Hub) + Women Hub tile + one generic modal for all | **ECOSYSTEM_ITEMS verbatim** (AI Analysis · AI Crop Scanner · My Diary · Profit & Loss · Government Schemes · My Land Records (7/12) · Agriculture News & Audio · Ads & Promotions · Invite & Earn · Coins & Rewards · Courses · Agri Market · Climate & Water — 13 tiles; Tree Plantation removed 2026-12-18) — no Women Hub tile | All Tools menu | ✅ fixed — all 16 hubs are dedicated web-parity pages under `lib/screens/ecosystem/` (4 test batches); Women Hub tile removed (persona, not a hub). **2026-12-18 (user decision):** the 14 tiles render in the user-mandated order above (AI Analysis first → Climate & Water last — enforced in `MenuToolItem.allTools`, id-based routing unaffected) and each card shows **only the label in the user's selected language** (en/hi/mr triples mirror each ecosystem page's own trLang title; the old fixed Devanagari-title + English-subtitle pair is gone). English "Climate & Water" intentionally deviates from the web canonical "Climate" (user's wording). The `/menu` page header language toggle now actually reaches the sheet (previously dead) and persists via `StorageService.saveLanguage`. Tests: `test/all_tools_menu_test.dart` (5 — id order + en/hi/mr single-language grids + toggle relabels); live Playwright 11/11 (landing sheet order, tile navigation, mr/hi relabel). |
| Ratings / Saved / Refer profile screens (list-style) | **Ratings & Reviews** center (Pending/Received/Given + reply), **Saved & Following** (4 tabs), **Invite & Earn** (stats + banner + invites) | `/ratings`, `/saved`, `/farmer/referrals` | ✅ fixed — replaced by `RatingsCenterPage` / `SavedFollowingPage` / `InviteEarnPage`; profile rows + routes repointed |
| Woman Hub: 12-tile stub menu (demand board, orders, store, chat… "Coming Soon") | **Dashboard · My Business & Management · Kitchen Garden Planner · Home Enterprise Income** (exactly 4, `mainfeatures.md` §3.7) | womenShg persona landing | ✅ fixed — 4 dedicated web-parity pages under `lib/screens/woman_hub/` (live CRUD); out-of-scope stubs removed |
| `agriMarketSeller` missing from the app roster | **Agri Market Seller** persona + 12-tile menu (Dashboard · Shop Profile · My Products · Stock Management · Orders Received · Enquiry Management · Quotation Management · Offers & Discounts + routed extras Earnings · Reviews · Reports · Insights) | persona roster + `/agriMarketSeller*` | ✅ fixed — persona added to the roster; 12 dedicated web-parity pages under `lib/screens/agri_market_seller/` (live CRUD) |
| Today's Schedule | **Todays Schedule** (as-is) | milk vendor | ⬜ open (module not started) |
| Booking Requests (equipment) | **Booking Request** (singular) | equipment owner | ⬜ open (module not started) |
