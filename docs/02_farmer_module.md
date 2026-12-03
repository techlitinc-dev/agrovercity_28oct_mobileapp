# 02. Farmer Module (persona key: `farmer`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: `lib/screens/farmer_landing_screen.dart` — every feature tile pushes a **dedicated page** under `lib/screens/farmer/` (shared scaffold: `farmer_page_common.dart`). Bottom-sheet modals were replaced by pages in the Dec-2026 parity pass; dev routes exist in `lib/main.dart` (`/#/rent-machinery`, `/#/vyapari-requirements`, …).

**Labeling (mandatory):** all feature names below use the website's exact labels from `docs/13_web_canonical_labels.md` (`navItems.ts` verbatim) — bilingual forms included. The app must render these labels as-is; current app page names are noted where they still differ.

---

- [x] **Dashboard** (Farmer Cockpit) — `FarmerCockpitPage` — web `/farmer` (`FarmerHome`) parity
  - Identity badge + telemetry pills: `GET /v1/users/me/dashboard/farmer`, `GET /v1/weather`
  - **Overview cards** (web FarmerHome): Active Lots → "My Lots" (Post & manage produce listings → `MyProducePage`), Mandi Rates → "N Commodities" live count ("Vyapari buying rates · tap for government prices" → `MandiPricesPage`), Booked Transport → "Book a Vehicle" (Post demand & compare transporter offers → `BookVehiclePage`), Coins & Rewards → live balance ("Redeemable on Agri Market" — **display-only card**; the standalone Coins page was removed from the app, web sidebar has no Coins entry)
  - **Quick actions**: AI Crop Doctor (Scan leaf & disease), Post Crop Lot (Sell direct to buyer → `MyProducePage`), Book a Vehicle (Demand & transporter applications), Rent Yantra (Tractor & rotavator → `RentMachineryPage`), Farm Diary (P&L & cashbook → `FarmDiaryPage`)
  - **Buyers Are Looking For Your Crops**: top-3 from `GET /v1/demands/matches` (browse fallback) — crop · qty · up to ₹/unit · buyer · district · neededBy → `VyapariRequirementsPage`
  - **Nearby Mandi Live Rates**: top-3 vyapari rates (commodity, mandi • variety, modal ₹/q, trend %) + "Full Analytics →"; empty state when the board is unseeded (currently is)
  - **Today's Farm Action**: "N/M Done" counter + five newest tasks from `GET /v1/dashboard/home` (`/v1/tasks/today` fallback); checkbox → `POST /v1/tasks/{task_id}/done`, dismiss X → `POST /v1/tasks/{task_id}/dismiss` (KYC-upload tasks like "Upload your PAN card to complete KYC — Today" surface here)
  - **Agronomist Advisory**: teal bot box from `dashboard/home.intelligence` (`GET /v1/intelligence` fallback); "No advisory available right now." when empty (currently is)
  - Data flow: one-shot `GET /v1/dashboard/home` (weather, tasks, mandiRates, intelligence, notifications) with the web's fallbacks; coins from `GET /v1/gamification/status`
- [x] **My Diary** (ecosystem sidebar label; cockpit quick action: **Farm Diary**) (routed from cockpit quick action, web `/farmer/diary`) — `FarmDiaryPage` (route `/#/farm-diary`)
  - P&L cards (Total Crop Income / Total Farm Expenses / Net Farm Profit) from `GET /v1/diary/analytics/summary`; entries list from `GET /v1/diary/entries`
  - Add Diary Entry dialog (8 entry types, per-type categories, crop/party/tradeType for trades, amount, date, notes) → `POST /v1/diary/entries` (server awards ~15 AgriCoins per entry); delete → `DELETE /v1/diary/entries/{entry_id}`
- [x] **My Crops / माझी पिके** — `MyCropsPage` (tabs: My Crops / NPK Calculator) — `GET /v1/farmer/crops`, `PATCH /v1/farmer/crops/{cycle_id}`
  - **Fertiliser Recommendation (NPK)** (web parity: `/farmer/crops` → NPK Calculator tab): form with N/P/K kg-per-hectare inputs (defaults 40/20/10), crop dropdown (Wheat/Onion/Soybean/Tomato/Cotton), soil dropdown (Black/Red/Alluvial/Clay) → `POST /v1/advisory/npk` → result card with Urea/DAP/MOP kg-per-acre dosage tiles + server recommendation lines
- [x] **AI Crop Plan / पीक नियोजन** — `AiCropPlanPage` (tabs: Plan My Season / My AI Plans) — web `/farmer/crop-plan` (`AiCropPlanView`)
  - **Plan My Season** (web parity form): Soil Type (Black regur / Red laterite / Alluvial / Clay), Irrigation (Drip / Sprinkler / Flood-canal / Rainfed), Plot Size (acres, default 2), District (default Nashik), Season (Auto-detect / Kharif / Rabi / Zaid — calendar auto-detect: Jun–Oct Kharif, Mar–May Zaid, else Rabi), Crop History chips → `POST /v1/advisory/crop-plan` → 2–3 option cards (crop, variety, rationale, est. profit, tiles for sowing window / duration / water need / expected yield / est. cost / market outlook, key risks, task checklist) + Profit/Revenue/Cost comparison bars + rotating progress messages while Gemini generates
  - **Confirm Plan** → `POST /v1/advisory/crop-plan/confirm` (`{crop, district, season, rationale, planDetails}`) → creates a real crop cycle + scheduled tasks (`{cropCycleId, created, taskIds}`); card flips to "Plan Confirmed" with a "Planned" badge (also for crops already in cycles) — "nothing is saved until you confirm"
  - **My AI Plans** (web parity): `GET /v1/farmer/crops` filtered `fromPlanner == true`, newest first — crop, season, planned date, variety, stage chip, Duration/Yield/Est. Profit tiles, expandable plan details (sowing window, water, est. cost, revenue, rationale), "Update stage in My Crops" cross-link. Stats row: My AI Plans count, auto-detected season, total planned profit (Σ `planDetails.expectedProfitPaisa`, indicative)
  - Notes: the Gemini upstream can take 60–90 s live (app timeout 150 s; repeats are server-cached — `cached: true`); the model may return `expectedProfitPaisa`/`estimatedRevenuePaisa` = 0 (rendered as-is, same as the web). The old static 4-phase mock (`getAiCropPlanData`) was removed; `POST /v1/advisory/sowing-intent` is not used by this page.
- [x] **AI Doctor** — `AiCropDoctorPage` (app tile renamed to the canonical sidebar label **AI Doctor**; the page title keeps "AI Crop Doctor", the web's in-page heading / cockpit quick action) — web `/farmer/crop-doctor` (`AiCropDoctorView`) 3-step diagnosis-desk parity (NPK moved to My Crops → NPK Calculator, matching the web)
  - **Step 1 "What do you want to check? / क्या जांचना है?"** — 5 scan-mode cards verbatim (Leaf Disease / पत्ती रोग "Spots, blight, rust, mildew" · Insect / Pest "Caterpillars, sucking pests, mites" · Nutrient Deficiency "Yellowing, stunted growth" · Weed / खरपतवार · Full Checkup "Overall plant health")
  - **Step 2 "Add a clear photo / फोटो लें"** — Take Photo (camera) / Upload File via `image_picker`, JPEG/PNG ≤ 5 MB enforced, preview + remove, "No photo yet…" placeholder + daylight/steady-phone tip (blurry/dark photos rejected)
  - **Step 3 "Which crop? / कौन सी फसल?"** — search box with 250 ms-debounced suggestions from `GET /v1/reference/crops-suggest?q=&limit=8`, free-text "✏️ Others / अन्य", 8 quick chips verbatim (Soybean (JS 335) · Onion (Garwa) · Wheat (Lokwan) · Cotton · Tomato · Maize · Chickpea · Sugarcane); default Soybean (JS 335)
  - **Diagnose / निदान करें** → multipart `POST /v1/advisory/disease-scan` (`image`, `cropHint`, `scanMode`, `plotId`) with 90 s timeout + the web's per-mode progress step messages and elapsed timer; `retake` responses surface as retake messages
  - **Result card** ("Doctor Desk Ready" empty state otherwise): severity badge (Low / Moderate / High Risk), confidence %, disease name, crop + Causal Agent, Symptoms, **Treatment Plan (उपचार)** tabs All / Biological / Chemical / Organic (chemical + dosage + est. cost ₹/acre · organic remedy · biological control/IPM), Preventive Care, Safety Precautions, Download prescription (.txt, conditional web download via `lib/utils/file_download.dart`) + WhatsApp share (`wa.me`)
  - **Recent Field Scans — N Record(s)**: `GET /v1/advisory/disease-scans` (newest diagnosis auto-opens on the desk; tap a record to reopen it), delete → `DELETE /v1/advisory/disease-scans/{scan_id}`; `GET /v1/advisory/pest-radar` remains available. Old static mock (`getAiCropDoctorData`/`diagnoseCropPhoto`) removed.
- [x] **Rent Machinery** — `RentMachineryPage` (tabs: **Find Equipment** / **My Requests (N)**) — web `/farmer/equipment` (`EquipmentRentalView`) parity
  - **Find Equipment toolbar**: top **Request Equipment** button (demand-post form), "Search machine or type…" (300 ms debounce → `q`), **All types** dropdown (`type`), **Any operator option** (With operator / Without operator → `operator`), **District / area** (`district`), date picker (mm/dd/yyyy — client-side `nextAvailableDate` ≤ date), sort (Latest · Rate: low → high · Rate: high → low · Next available — client-side); empty board: "No equipment matches these filters. Try widening the area or date."
  - **Machine cards** (web verbatim): type chip, **Verified Owner** badge, name, "location · by ownerName" (— fallback), rate "₹N/acre|/hr" (`pricingUnit` perAcre→/acre else /hr), **Operator** row (With operator / Without operator / Operator optional), **Next Available** ("Ask owner" when unset), **View Details** + **Request Equipment** (slot picker → quote → book sheet)
  - **My Requests (N)**: status chips verbatim **All · Pending · Accepted / Upcoming · Completed · Declined / Cancelled** (web mapping: pending → `pending`; upcoming → `booked`+`in_progress`; completed; closed → `rejected`+`cancelled`+`declined`); empty states "No requests yet — find equipment and send one." / "No {tab} requests right now."; demand posts + bookings with cancel
  - Browse/book: `GET /v1/equipment` (`type`/`q`/`district`/`operator`), `GET /v1/equipment/{equipment_id}/slots`, `POST /v1/equipment/{equipment_id}/quote`, `POST /v1/equipment/slots/{slot_id}/book`, `POST /v1/equipment/slots/{slot_id}/waitlist`
  - My side: `GET /v1/equipment/my-bookings`, `POST /v1/equipment/bookings/{booking_id}/cancel`
  - **Post Equipment Request** (web parity): `POST /v1/equipment/demand-posts`, `GET /v1/equipment/demand-posts/mine`, `DELETE /v1/equipment/demand-posts/{post_id}` — farmer posts a machine need, owners quote
  - Notes: empty server board falls back to sample machines (marked with a banner); demo bookings are kept locally like `_localCreatedLots`.
- [x] **My Produce / माझे उत्पादन** — `MyProducePage` (app tile + page title aligned to the canonical label) — `POST/GET /v1/market/lots`, `GET /v1/market/lots/{lot_id}`, `PUT /v1/market/lots/{lot_id}`, `POST /v1/market/lots/{lot_id}/submit-for-review`, `POST /v1/market/lots/{lot_id}/mark-sold`, `POST /v1/market/lots/{lot_id}/relist`, `GET /v1/market/lots/{lot_id}/offers`, `POST /v1/offers/{offer_id}/accept`, `POST /v1/offers/{offer_id}/reject`
  - **Post New Produce Lot** (web `ProduceLotsView` form parity, verbatim labels): "List your harvested crop — buyers contact you directly as soon as you post" — **Crop** ("Type to search crops — e.g. Onion, Soybean, कांदा"; catalog from `GET /v1/reference/crops-suggest?q=&limit=100`, client-filtered), **Variety** ("e.g. JS 335, Nashik Red"), **Quantity (q)** (default 20), **Quality Grade** (Grade A (Export/Premium) · Grade B (Standard) · Grade C (Commercial) · Ungraded (Field run)), **Expected Price (₹/q)**, **Village / Taluka** ("e.g. Khed, Niphad"), **Harvest Date** (date picker → ISO `harvestDate`), **Pickup Location / Gate** (→ `location`), **Produce Photo** (Upload Photo / Uploading… / Change Photo via `POST /v1/uploads`, preview + "A real photo of your produce gets the most buyer leads.") → **Post Produce Lot** posts `LotRequest` `{crop, variety, quantityQuintal, grade, expectedPricePerQuintal, location, village, harvestDate, photos, submitForReview: false}`; success notice "Produce lot posted — buyers can contact you now."; KYC-gated server-side — rejections show the web's "Complete your identity verification (KYC) to post produce — your lot was not published." (no local fake lots). The web's edit mode ("Edit Produce Lot" / `PUT /v1/market/lots/{id}`) is not yet in the app.
- [x] **Vyapari Requirements / व्यापारी मागण्या** — `VyapariRequirementsPage` (tabs: **Matches your crops** / **All requirements** / **My Applications (N)**) — web `/farmer/demands` (`BuyerDemandsView` + embedded `MyIndustrialApplicationsView`) parity
  - **Filter toolbar** (All requirements tab → `GET /v1/demands/browse` params): Crop (`crop`), District (`district`), supply basis ("One-time + recurring" / "One-time only" / "Recurring only" → `supplyType`), Min q / Max q (`quantityMin`/`quantityMax`), Supply date (mm/dd/yyyy → `supplyDate`)
  - **Feeds**: matches from `GET /v1/demands/matches`; empty states verbatim — matches: 'No open requirements match your crops yet. Try the "All requirements" tab or add crops to your profile.'; all: "No open requirements match these filters. Try widening the crop, area or quantity."
  - **Apply to a demand**: `POST /v1/leads` (price, quantity, supply basis one-time/recurring, location, message, optional MPIN; server enforces KYC)
  - **My Applications (N)**: header + **Browse requirements** button (jumps to the browse tab); status chips with counts **All · Submitted · Contacted · Deal completed · Closed** (Closed = dismissed + withdrawn + rejected); list from `GET /v1/leads/mine?filter=received&source=demand` (exact web call); cards show demand/buyer, offered ₹/q + qty, status chip, **Withdraw** → `PATCH /v1/leads/{lead_id}` `{status: withdrawn}`; empty state "No applications here yet. Browse requirements and apply with your quote."
  - The web's current view has no My Deals tab or audience toggle — the app's old Demands/My Deals tabs were removed (deals stay reachable via My Connections). Demand cards cross-link to My Produce ("List Lot"). Note: `GET /v1/broker/buyer-requirements` is broker-role only (verified `FORBIDDEN_ROLE` for farmer tokens) — farmers use `/v1/demands/*`.
- [x] **Rent Land** — `RentLandPage` (tabs: Browse Land / My Needs / My Leases) — web `/farmer/land`
  - Browse: `GET /v1/land/listings` (public farmland discovery — farmer-facing; `GET /v1/land/requirements/browse` is the landlord board, `FORBIDDEN_ROLE` for farmers)
  - Needs: `POST /v1/land/requirements`, `GET /v1/land/requirements/mine` — **KYC-gated server-side** (`KYC_REQUIRED`); the page surfaces the KYC message instead of posting
  - Lease flow: `POST /v1/land/lease-requests`, `GET /v1/land/lease-requests/mine`, `GET /v1/land/leases`, `POST /v1/land/leases/{lease_id}/payments` (Pay Rent dialog)
- [x] **My Connections / माझे संपर्क** — `MyConnectionsPage` — web `/farmer/connections`
  - Trade partners derived from `GET /v1/farmer/deals`, **Sent Applications / Received Enquiries** from `GET /v1/leads/mine` (web `MyConnectionsView` parity), following list from `GET /v1/users/me/follows`, chat rooms via `POST /v1/broker/deals/{deal_id}/chat-room`
- [x] **Mandi Prices / बाजारभाव** — `MandiPricesPage` (tabs: **Prices (N)** / **My Alerts (N)** with live counts) — web `/farmer/mandi` (`MandiPricesView`) parity
  - **Meta strip**: Reported (`reportedDate`) · District (live) · Source ("Government open data") · Records ("N · HH:MM" = `total` + `fetchedAt`) + Refresh → `POST /v1/mandi/live/refresh` (web notices: "Prices refreshed from the government feed." / "Upstream refresh failed — showing the last available prices.")
  - **Prices toolbar** (server filters by district only; the rest are client-side, web `boardRows` parity): District input + **Apply** (`GET /v1/mandi/live?district=`), "Search commodity… / पीक शोधा", **All mandis / All varieties / All grades** dropdowns (distinct from rows), **Sort by** (Highest modal price · Lowest modal price · Commodity A–Z · Mandi A–Z), **Watchlist (N)** star toggle + Clear filters
  - **Row cards**: commodity, mandi, variety/grade, modal ₹ + min–max, trend; per-row **watch star** (`POST /v1/mandi/watchlist`, `DELETE /v1/mandi/watchlist/{slug}` — web `slugOf`) and **alert bell** (opens New Alert pre-filled with crop/mandi/current modal)
  - **My Alerts → My Price Alerts / माझे अलर्ट (N)**: "Get notified when a reported mandi rate crosses your target." + **New Alert** → "Create Mandi Price Alert" dialog (crop + suggestions, target ₹/quintal, "Set Price Alert"/"Saving…") → `POST /v1/price-alerts` `{crop, targetPrice, above: true, district, mandi?}`; cards show crop, ≥ ₹target/qtl chip, **HIT** badge when `currentModal ≥ target`, district · mandi, current modal, delete → `DELETE /v1/price-alerts/{alert_id}`; list from `GET /v1/price-alerts`; empty state "No alerts yet — create one and we will watch the market for you."; watched-commodity chips with remove below
  - Also wired: `GET /v1/mandi/live/filters`, `GET /v1/mandi/prices`, `GET /v1/mandi/prices/history`, `GET /v1/mandi/compare`, `GET /v1/mandi/forecast` (detail/analytics sheet is web-only for now)
- [x] **Book Vehicle** — `BookVehiclePage` (tabs: Book Vehicle / My Bookings with status chips All · Ongoing · Upcoming · Previous · Cancelled) + `TransportBookingDetailPage` (tracking stepper, POD OTP, confirm-delivery, cancel) — web `/farmer/transport` + `/farmer/transport/:id`
  - `POST /v1/transport/fare-estimate`, `POST/GET /v1/transport/bookings`, `GET/PATCH /v1/transport/bookings/{booking_id}`, `GET /v1/transport/bookings/{booking_id}/pod-otp`, `POST /v1/transport/bookings/{booking_id}/confirm-delivery`, `POST /v1/transport/bookings/{booking_id}/cancel`
  - Notes: server fare table is currently unseeded (every `vehicleType` → `UNKNOWN_VEHICLE_TYPE`, `fare-trends` sampleSize 0), so the page falls back to an indicative local estimate (base + per-km per vehicle type, labelled as indicative) and keeps the booking locally as "Pending Confirmation" when the POST is rejected. POD OTP + confirm-delivery wired for server bookings.

### Routed extras (web `/farmer/*` outside the sidebar — **not in the app**)

`mainfeatures.md` §3.1 lists three web routes outside the farmer sidebar: Agri Export desk (`/farmer/export`), Post to Buyers (`/farmer/post-to-buyers`), Coins (`/farmer/coins`). They are **not part of the web Farmer Menu** (`docs/13` §2) and were **removed from the app** (Dec-2026): no landing-grid tiles, no pages, no dev routes. The only remnant is the Farmer Cockpit's **Coins & Rewards** overview card, which stays as a display-only live balance (web FarmerHome parity — the web card links to `/farmer/coins`, but the app no longer ships that page).

---

## App Design & Theme

Reference image: `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png`. Shared tokens: `docs/12_app_design_theme.md`.

- **Header:** emerald gradient (`#2E7D32 → #388E3C → #43A047`, bottom radius 28) with brand leaf + `Agrovercity`, `● Live Data` pulse badge (`#00E676`), circular farmer avatar, notification bell with red badge, `EN / HI / MR` switcher.
- **Search:** full-width white pill — placeholder "Search farming services, crops, pests..." with mic icon.
- **Promo carousel:** auto-advancing `PageView` banners (crop advisory orange-yellow, seeds discount, live mandi ticker) with active-pill page dots.
- **All Services 3×2 pastel grid:** rounded 18 px cards, circular icon + label — Crop Health (mint), Market Prices (peach), Weather Advisory (sky), Soil Testing (sand), Agri Loans (gold), Government Schemes (rose).
- **Bottom nav (sculpted):** `Switch Persona` (left) | floating circular green **AI Bot** FAB with sparkles (center notch) | `All Tools` (right).
- **Module tiles** follow the same pastel-card language: Rent Machinery (sky / tractor), Vyapari Requirements (peach), Rent Land (mint / teal), My Connections (lavender), Book Vehicle (blue), Mandi Prices (gold `#FFF8E1` with green/red rate deltas) — 11 tiles mirroring the web Farmer Menu 1:1.
- **Feature pages** share one scaffold (`FarmerPageScaffold` in `lib/screens/farmer/farmer_page_common.dart`): emerald-gradient app bar (`#2E7D32 → #388E3C → #43A047`, bottom radius 24) with back button, icon + title/subtitle, **refresh button** (`FarmerRefreshButton` — spins while the page's load future re-runs, tooltip Refresh / रिफ्रेश / रीफ्रेश, wired to every page's existing fetch method via `onRefresh`), `● Live` badge, pill tab bars, pastel-bordered cards, status chips, EN/HI/MR strings — same language as the landing header.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.1)

The web **Farmer Menu** is the canonical options list — the mobile farmer landing grid mirrors it 1:1, and each tile opens a dedicated page with the web page's tabs/options:

| Web option (canonical label — `docs/13`) | Web route | Mobile tile → page |
| :--- | :--- | :--- |
| **Dashboard** (farmer cockpit) | `/farmer` | Dashboard → `FarmerCockpitPage` (page heading "Farmer Cockpit"; + `FarmDiaryPage` via quick action, `/farmer/diary`) |
| **My Crops / माझी पिके** — crop records | `/farmer/crops` | My Crops → `MyCropsPage` |
| **AI Crop Plan / पीक नियोजन** | `/farmer/crop-plan` | AI Crop Plan → `AiCropPlanPage` (Plan My Season / My AI Plans tabs) |
| **AI Doctor** | `/farmer/crop-doctor` | AI Doctor → `AiCropDoctorPage` (tile renamed per `docs/13`; page heading keeps "AI Crop Doctor") |
| **Rent Machinery** — rental browse/booking (+ Post Equipment Request) | `/farmer/equipment` | Rent Machinery → `RentMachineryPage` |
| **My Produce / माझे उत्पादन** — produce lots | `/farmer/lots` | My Produce → `MyProducePage` |
| **Vyapari Requirements / व्यापारी मागण्या** — buyer demands board (incl. industrial applications) | `/farmer/demands` | Vyapari Requirements → `VyapariRequirementsPage` |
| **Rent Land** — farmland leasing browse | `/farmer/land` | Rent Land → `RentLandPage` |
| **My Connections / माझे संपर्क** — trade connections | `/farmer/connections` | My Connections → `MyConnectionsPage` |
| **Mandi Prices / बाजारभाव** (+ My Alerts: watchlist + price alerts) | `/farmer/mandi` | Mandi Prices → `MandiPricesPage` |
| **Book Vehicle** — transport booking + detail/tracking | `/farmer/transport`, `/farmer/transport/:id` | Book Vehicle → `BookVehiclePage` + `TransportBookingDetailPage` |

**Routed extras (web-only — removed from the app):** Agri Export desk (`/farmer/export/*`), Post to Buyers (`/farmer/post-to-buyers`), Coins (`/farmer/coins`) exist on the web outside the sidebar (`mainfeatures.md` §3.1) but are **not implemented in the app** — the landing grid mirrors the 11-item Farmer Menu exactly; the cockpit Coins & Rewards card is display-only.

The farmer also sees the shared Ecosystem Hubs (§2.3, see `docs/01`). Theme per `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png` — emerald gradient header, pastel 3×2 grid, AI Bot FAB.
