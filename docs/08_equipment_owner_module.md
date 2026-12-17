# 08. Equipment Owner Module (persona key: `equipmentOwner`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Equipment Owner console (`/equipment*` — Dashboard, My Equipment, Equipment Schedule, Booking Request (singular, verbatim), Progress Status) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.5.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: **`EquipmentOwnerLandingScreen`** (`lib/screens/equipment/equipment_owner_landing_screen.dart`) — the Farmer landing layout end-to-end (emerald header + search, banner carousel, All Services grid of the 5 canonical tiles + a Maintenance & TDS cell, live "My Equipment Desk" context card from `GET /v1/equipment/owner/dashboard`, bottom nav Switch Persona · AI Bot · All Tools), purple `#7B1FA2` accents. Routed from `HomeScreen` + ALL persona-switch callbacks (the `equipmentOwner` branch added to the farmer/WH/AMS/landlord/transporter/vyapari landings' switchers).
> **2026-12-15 reliability pass:** the Add Equipment form starts **empty** with per-field trilingual hints, and the My Equipment fleet renders the shared `LoadErrorState` (message + Retry) on load failure instead of a silent empty screen — `ApiService.lastLoadError('equipment.list')`, 8 s `listTimeout` (pattern in docs/02 intro).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §6 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `EquipmentDashboardPage`: Add Equipment / View Requests action cards (web `/equipment`), **Availability Summary** (CalendarDays header + **View Calendar →** → Equipment Schedule; **Verified machines** / **Documents under review** counts from fleet `docStatus`), pending strip (**Booking Requests** header + **View All →**, "N farmer equipment requests waiting for your quote" banner + per-request **Review** rows, "No pending requests right now."), machines/out-now/pending tiles, earnings card (weekly income, next payout, damage claims, utilization, next service). **No maintenance section, no TDS row** (the web dashboard has neither — removed 2026-12-10) — `GET /v1/equipment/owner/dashboard` (E1), `owner/requests?status=pending` (E8), `demand-posts` (E18), `owner/fleet` (E4)
- [x] **My Equipment** — `MyEquipmentPage`: fleet cards (model, type, hourly/daily rate, location, availability), add/edit via the web **Add Equipment** form (`POST|PUT /v1/equipment` — `EquipmentUpsertRequest`: Equipment Name*, Type* (Autocomplete suggestions derived from the public browse list + static fallback), District / Operating Area*, Operator Option* (Without operator / With operator / Operator optional), Rate (₹)*, Pricing Unit* (Per hour / Per acre / Per day; **Per-Day Rate (₹)** shown only for Per day), Capacity / Spec, Min Booking Qty, **Fuel included** switch, Travel charge (optional), Photo → image_picker + `POST /v1/uploads` → `photos: [url]`, Notes; submit **List Equipment**; success "Equipment listed — it appears after the document review.", KYC-gate message verbatim), pricing-rules dialog (`PUT .../pricing-rules`) — E4-E6
- [x] **Equipment Schedule** — `EquipmentSchedulePage`: machine picker + slot cards (green booked / grey open, times, booked-by) via `GET /v1/equipment/{id}/slots` (reuses the farmer module's `getEquipmentSlots`, 7b — not duplicated) — E7
- [x] **Booking Request** (singular, verbatim) — `EquipmentBookingRequestsPage`: **Farmers Looking for Machines** demand board above the inbox (`GET /v1/equipment/demand-posts` — machineType, `budget ₹N/hr` chip, farmer, dateFrom → dateTo, acres, village, notes; **Quote Your Rate** → dialog Your Rate ₹/hr · Message · Available From/Until → `POST /v1/equipment/demand-posts/{post_id}/quotes {rateRupees?, message, availableFrom?, availableTo?}`, "Quote sent — the farmer is notified."); merged owner/requests + bookings/pending (deduped) inbox, Approve / Counter (`{revisedRateRupees, reason?}`) / Reject-with-reason — E8-E11, E18-E19. **Slot bookings arrive in this inbox** (2026-12-17 live-verified): the farmer's rebuilt **Request `<machine>`** form → `POST /v1/equipment/slots/{slotId}/book` lands in `GET /v1/equipment/owner/requests?status=pending` with the full work line (`workType`, `workQuantity`+`workUnit`, `slotName`, `priceRupees`, `farmerName`, `farmerTermsAcceptedAt`).
- [x] **Progress Status** — `EquipmentProgressStatusPage`: **Refresh** button (spins while loading) + **Upcoming / Completed** tabs (`GET /v1/equipment/owner/requests?status=upcoming|completed` + client-side status guard; per-tab empty states "No upcoming jobs"/"Accepted requests appear here." · "No completed jobs yet"/"Completed work appears here."), job cards with web quick actions — **Start Work** (`jobStatus: work_started`, "Work started.") on booked/accepted/approved, **Complete Work** (`jobStatus: completed`) on in_progress, **Rate farmer** (stars + review → `POST /v1/ratings {bookingKind: "equipment"}`) on completed — plus the execution update dialog (`POST .../execution {jobStatus, notes?, hoursLogged?, acresCovered?}`), check-in (**real device location required since 2026-12-17** — new `geolocator`-based `lib/utils/location_helper.dart`; the server 422s without coordinates, so the old hardcoded "Nashik APMC" fallback that wrote fake rows into the DB was removed — when the position is unavailable (denied/off) the check-in is blocked with an actionable trilingual message instead of sending fabricated data), invoice view, booking chat (`GET .../chat-room` → `ChatThreadPage`), damage-claim cards (add/resolve, rose accent) + TDS row — E12-E17
- Supporting: damage claims `GET/POST /v1/equipment/owner/damage-claims`, `POST .../resolve`; TDS `GET /v1/equipment/owner/tds-statements` — wired in-flow per the parity note (not separate menu entries)

---

## Implementation Notes (2026-12-08; dashboard/requests/jobs web-parity gap closed 2026-12-10; Add Equipment form + dashboard trim 2026-12-10 (2))

- **Add Equipment form (2026-12-10 (2)):** `MyEquipmentPage._showMachineForm` rebuilt to the web `/equipment/machines` sheet — all fields of `EquipmentUpsertRequest` (Equipment Name*, Type* w/ Autocomplete suggestions derived from `GET /v1/equipment` browse distinct types + static fallback, District / Operating Area*, Operator Option* (withoutOperator/withOperator/both), Rate (₹)* pre-filled 600, Pricing Unit* (perHour/perAcre/perDay; Per-Day Rate (₹) field appears only for perDay), Capacity / Spec, Min Booking Qty, Fuel included switch, Travel charge (optional), Photo via image_picker → existing `ApiService.uploadAvatarImage` (`POST /v1/uploads` multipart `files`) → `photos: [url]`, Notes). Payload mirrors the web submit: `perAcreRate` only for perAcre (= Rate), `ratePerDay` only for perDay, `minBookingQty` when > 0. Success "Equipment listed — it appears after the document review."; KYC-gate error shows the web message verbatim. Entry button renamed **Add Machine → Add Equipment** (web parity); edit mode = PUT with "Save changes".
- **Dashboard trim (2026-12-10 (2)):** the web `/equipment` dashboard has **no maintenance section and no TDS row** — both removed from `EquipmentDashboardPage` (the E2-E3 402-degrade maintenance block, the E17 `tds-statements` call and the `TDS (194-O)` earnings cell dropped). Earnings card keeps This week / Next payout / Damage claims / Utilization / Next service. Progress Status keeps its own damage-claims + TDS row (not the home page).
- **API methods E1-E19** in `api_service.dart` (equipment block after the vyapari V-block). Reuse over duplication: machine slots reuse the farmer module's `getEquipmentSlots` (7b) — same signature, not re-created; farmer rating reuses the shared `submitRating` (`POST /v1/ratings`, `bookingKind: "equipment"`); the photo reuses `uploadAvatarImage` (generic `/v1/uploads`); Type suggestions reuse the farmer browse `getEquipmentList` (7a).
- **E18-E19 (2026-12-10):** `getEquipmentDemandPosts()` — GET `/v1/equipment/demand-posts` (keys `data|items|posts|demandPosts`); `quoteEquipmentDemandPost(postId, payload)` — POST `/v1/equipment/demand-posts/{post_id}/quotes` `{rateRupees?, message, availableFrom?, availableTo?}` (web quotes pre-filled from the post's budget/dates; one open quote per owner per post — re-quoting updates it). **Quotes reach the farmer (2026-12-17):** the quote lands in the farmer's `/v1/equipment/demand-posts/mine` post row (`quotes[]`) — the farmer's Rent Machinery → My Requests card shows **View quotes (N)** → Owner Quotes sheet (owner name, ₹/hr, availability, message). The standalone `GET .../quotes` 405s (gapmodule0 #25).
- **E8 status param (2026-12-10):** `getEquipmentOwnerRequests({String? status})` → `?status=pending|upcoming|completed` (swagger-verified optional query param). Dashboard strip reads `status=pending`; Progress Status tabs read `upcoming`/`completed` and keep a client-side status guard so a server that ignores the param still shows the right tab.
- **Live web structure verified from the website source (2026-12-10):** `/equipment` dashboard = KYC banner · **Add Equipment** ("List a machine with pricing, operator option and photos.") + **View Requests** ("N pending — A bookings · B equipment requests") cards · Pending Requests/Upcoming Jobs/Machines tiles · **Availability Summary** + **View Calendar →** (`Verified machines`/`Documents under review` = fleet `docStatus` split) · pending strip (demand quote banner + per-row **Review** + **View All →**, "No pending requests right now."). `/equipment/requests` = **Farmers Looking for Machines** ("N open", "Scanning farmer requests…", `budget ₹N/hr` chip, " Quote Your Rate" → "Send Quote") over the **Booking Requests** inbox. `/equipment/jobs` = **Refresh** + **Upcoming/Completed** tabs, cards with Start Work (`work_started`)/Complete Work/Rate farmer.
- **Live server truths (curl-verified on `65.20.92.22:8000`, dev equipmentOwner account):** `owner/dashboard`, `owner/fleet`, `owner/requests`, `bookings/pending`, `owner/damage-claims`, `owner/tds-statements` all 200 with real envelopes; `owner/maintenance` + `owner/analytics` → **402 ENTITLEMENT_EXCEEDED** (free plan — degrade to an honest Pro note, no crash); `/v1/equipment/my-bookings` → **403 FORBIDDEN_ROLE** for owners (renter-side view — not used); `POST /v1/equipment` → 422 without `{name, type, hourlyRate}` (client mirrors the same required fields); execution GET on an unknown booking → domain `BOOKING_NOT_FOUND`.
- **Tests:** `test/equipment_owner_landing_test.dart` (5) + `test/equipment_owner_module_test.dart` (13) — MockClient per endpoint; approve/reject POST paths + reject body asserted; dashboard web-parity sections (action cards, Availability Summary counts, pending strip Quote/Review) asserted and maintenance/TDS asserted absent; `?status=upcoming` wire param + Completed-tab switch asserted; demand-board quote POST body asserted; Add Equipment form asserts every web-parity field renders, Per-Day Rate appears only for Per day, the empty-submit required guard, and the **List Equipment** POST body (incl. `photos: []`). **Live Playwright suite** `test_equipment_owner.py` (18 checks — dashboard cards + web-parity action cards/Availability Summary + no-maintenance/TDS, fleet board, web Add Equipment form fields + guard, schedule board, demand board "Farmers Looking for Machines", requests board, progress tabs/claims/TDS; dev routes `/equipment-*` render lang=mr; run needs the app on :8085 built with `--dart-define=FLUTTER_WEB_CANVASKIT_URL=/canvaskit/` when the CDN is unreachable).
- Home parity: switching to Equipment Owner from ANY persona landing (farmer/WH/AMS/landlord/transporter/vyapari) closes the switcher and lands on the farmer-layout home — regression `test/equipment_owner_switch_test.dart` (6 tests, all green).
- Full suite 192/192, `flutter analyze` clean.

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Equipment owner persona tile — purple `#7B1FA2` on `#F3E5F5`), `images_reference/app_themeimg.jpg` (Vehicles category icon). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** purple accent (`#7B1FA2` / `#F3E5F5`) for fleet, bookings and earnings highlights; shared emerald brand header.
- **Fleet cards:** white rounded cards — equipment icon in lilac pastel square, model + year, hourly/daily rate, availability toggle, pricing-rules chip.
- **Schedule:** slot calendar with green booked / grey open slots; maintenance banner in amber.
- **Booking requests:** request cards with farmer avatar, dates, acreage, and `Approve / Counter / Reject` action row (green gradient / outlined / rose text).
- **Progress status:** execution timeline with check-in photo thumbnails, invoice row with PDF download, damage-claim card in rose accent (`#FCEEEF`).

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.5)

The web **Equipment Owner** menu defines the active options — mobile persona grid mirrors it (exactly these 5):

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/equipment` (alias `/equipmentOwner`) | Dashboard |
| My Equipment — machine registry | `/equipment/machines` | My Equipment |
| Equipment Schedule — availability calendar | `/equipment/availability` | Equipment Schedule |
| Booking Request — incoming rental requests (canonical label is singular) | `/equipment/requests` | Booking Request |
| Progress Status — job tracking | `/equipment/jobs` | Progress Status |

Damage-claim / settlement / contract endpoints in the checklist above back the Progress Status screen (in-flow, not separate menu entries).

Theme: purple accent (`#7B1FA2` / `#F3E5F5`) per the Equipment Owner persona tile in `images_reference/profile_switch/profile_switch.png`.
