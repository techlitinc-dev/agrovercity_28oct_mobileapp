# 09. Milk Vendor Module (persona key: `milkSeller` — canonical web ID per `mainfeatures.md` §1; the app roster currently uses `milkVendor`, see `gapmodule0.md`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Milk Vendor console (`/milkVendor*` — Dashboard, Vendor Desk: Today's Schedule / Clients / Bills & Payments / Milk & Rates, Punch Sheet Desk: Punch Sheet / Customer Passbook / Monthly Billing & Pay / Delivery Analytics) must be mirrored 1:1 — verbatim labels per `docs/13` (incl. "Todays Schedule" as-is), same dialogs and API calls. Scope = `mainfeatures.md` §3.6.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: **`MilkVendorLandingScreen`** (`lib/screens/milk_vendor/milk_vendor_landing_screen.dart`) — the Farmer landing layout end-to-end (emerald header + search, banner carousel, All Services grid of the 9 canonical tiles grouped Vendor Desk / Punch Sheet Desk, live "My Milk Round" context card from `GET /v1/milk-seller/analytics`, bottom nav Switch Persona · AI Bot · All Tools), dairy cream/gold `#C68A00` accents. Routed from `HomeScreen` + ALL persona-switch callbacks. **Persona mapping fixed 2026-12-09:** the server dropped the `milkVendor` quick-login persona (`PERSONA_OR_PHONE_REQUIRED`); the canonical web/server ID is **`milkSeller`** — `serverProfileType('milkVendor') → 'milkSeller'` (was the role-incorrect `dairyManager`, which gets `FORBIDDEN_ROLE` on the milk-vendor paths). All under `/v1/milk-vendor/*` (+ analytics under `/v1/milk-seller`).
> **2026-12-15 reliability pass:** the add-client form starts **empty** with per-field trilingual hints, and the clients list renders the shared `LoadErrorState` (message + Retry) on load failure instead of a silent empty screen — `ApiService.lastLoadError('milk.clients')`, 8 s `listTimeout` (pattern in docs/02 intro).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §7 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** (website `MilkVendorDashboard` parity, 2026-12-10) — `MilkDashboardPage`: eight stat cards — **Scheduled today · Delivered · Milk delivered · Collection value · Active clients · Open bills · Outstanding · Billed this month** — plus a **Due today** card (pending deliveries + "Open Todays Schedule →") and a **Go to** quick-link grid (Todays Schedule · Clients · Bills & Payments · Milk and Rates · Punch Sheet · Delivery Analytics). KYC banner when profile.kycVerified=false — `GET /profile` (MV3) + `/today?date&shift` (MV1) + `/clients` (MV4) + `/bills` (MV10)
- [x] **Todays Schedule → Vendor Desk** (website `VendorDesk` parity, 2026-12-10) — `TodaysSchedulePage`: five tabs — **Today** (`Today = MM/DD/YYYY` date chip + Morning/Evening shift + Refresh, Scheduled/Delivered/Milk delivered/Collection value summary chips, client punch rows with 0.5 L stepper, per-row save, idempotent `Save Day →` bulk CTA) · **Clients** (`MilkClientsPage` embedded) · **Bills** (`MilkBillsPage` embedded — Create bill / Record payment) · **Milk & Rates** (`MilkAndRatesPage` embedded — products/default rates/overrides) · **Settings** (business profile: business/display name, phone, WhatsApp +country code, address; billing defaults: bill prefix, default billing cycle monthly/fifteenDays/weekly/custom, default shift, UPI ID, payment instructions, default bill notes → `PUT /profile`) — `GET /today?date&shift` (MV1), `POST /deliveries`, `POST /deliveries/bulk` (MV7-MV9), `PUT /profile` (MV3)
- [x] **Clients** — `MilkClientsPage`: add/edit, pause/resume, **deactivate (confirm dialog)**, delivery-calendar sheet (green delivered / rose missed dots) — `GET|POST /clients`, `PATCH /clients/{id}`, `.../pause|resume|deactivate`, `.../calendar` (MV4-MV6)
- [x] **Bills & Payments** — `MilkBillsPage`: bills tab (Share Link / **Share PDF** / **Share Event** (WhatsApp/SMS/Link channels) / revise / cancel) + payments tab (record, void) — `GET /bills`, `POST /bills/preview`, `.../share-link|revise|cancel`, `GET /bills/{id}/pdf`, `POST .../share-event`, `GET|POST /payments`, `.../void` (MV10-MV13, MV12b)
- [x] **Milk and Rates** — `MilkAndRatesPage`: products tab + append-only rate rules with effective-from chips — `GET|POST /products`, `PATCH /products/{id}`, `GET|POST /rates` (MV14-MV15)
- [x] **Punch Sheet → Milk Seller Desk** (website `MilkSellerDesk` parity, 2026-12-10) — `MilkPunchSheetPage`: the SAME four-tab desk backs all four website routes — `/milkSeller/punch` = "Punch Sheet" (opens Deliveries), `/milkSeller/clients` = "Customer Passbook" (opens Clients), `/milkSeller/bills` = "Monthly Billing and Pay" (opens Bills), `/milkSeller/analytics` = "Delivery Analytics" (opens Analytics) — via `titleEn/Hi/Mr` + `initialTab` params. Tabs: **Clients** ("Delivery Clients (N)" + **Add Client with all options** — `client_form_sheet.dart`: name, WhatsApp with country code, alternate phone, delivery address/area, default product (from products API, Cow/Buffalo/Mixed fallback), default quantity litres, rate ₹/L, delivery schedule daily/alternateDays/specificWeekdays/weekly/monthly/oneTime with conditional weekdays chips / one-time date, start date, default shift, billing-cycle override, opening balance ₹, delivery notes → `POST|PATCH /clients`) · **Deliveries** ("Delivery Entries (N)" with from/to date pickers mm/dd/yyyy, per-entry rows litres + status + amber `Corrected` pill, corrections with MANDATORY reason, **Bulk Mark Day** sheet — date + mark-unlisted-as-missed + per-client delivered/missed/holiday) · **Bills** ("Monthly Bills" + Generate Bill, `MonthlyBillingPage` embedded) · **Analytics** (Month Liters + delivered days, Billed/Collected/Outstanding, Top clients (billed), 6-month liters trend, `MilkAnalyticsPage` embedded) — `GET /deliveries?from&to` (MV7), `POST /deliveries/bulk` (MV8), `PATCH /deliveries/{id}` (MV9), `GET /v1/milk-seller/analytics?month=` (MV2)
- [x] **Customer Passbook** (website parity 2026-12-10) — `CustomerPassbookPage`: the website's `/milkSeller/clients` route renders the SAME MilkSellerDesk as Punch Sheet — four tabs (Clients/Deliveries/Bills/Analytics), title "Customer Passbook", opening on the Clients tab ("Delivery Clients (N)" + Add client). The old standalone ledger was retired with this parity move; per-client history remains via the desk's Deliveries/Bills tabs. Public bill link `GET /v1/public/milk-bills/{token}` stays server-side
- [x] **Monthly Billing and Pay** (website parity 2026-12-10) — `MonthlyBillingPage`: standalone builds return the Milk Seller Desk titled "Monthly Billing and Pay" opening on the Bills tab (`embedded: true` keeps the compute-a-month preview → generate + generated-bills body for that tab) — `POST /bills/preview`, `POST /bills` (MV11)
- [x] **Delivery Analytics** — `MilkAnalyticsPage` (standalone + punch-desk tab): Month Liters card with delivered days, Billed/Collected/Outstanding (rupees), client summary, Top clients (billed), 6-month liters trend bars — `GET /v1/milk-seller/analytics[?month=]` (MV2)

---

## Implementation Notes (2026-12-10, later) — Four-route Milk Seller Desk + full Add Client

The website's `/milkSeller/{punch,clients,bills,analytics}` routes all render the **same** `MilkSellerDesk` (four tabs: Clients/Deliveries/Bills/Analytics), differing only in title and starting tab (`DESK_TITLE_BY_PATH`). The app now mirrors that exactly:
- `MilkPunchSheetPage` gained `titleEn/Hi/Mr` + `initialTab` params; the four app pages are thin wrappers — Punch Sheet (Deliveries), `CustomerPassbookPage` → Customer Passbook (Clients), `MonthlyBillingPage` standalone → Monthly Billing and Pay (Bills), `MilkAnalyticsPage` standalone → Delivery Analytics (Analytics). Both billing/analytics pages keep `embedded: true` bodies for the desk's own tabs.
- The old `CustomerPassbookPage` merged-ledger was retired (website has no such page).
- **Add Client with all options** — new `client_form_sheet.dart` replacing the 4-field dialog: name, WhatsApp/mobile with country code, alternate phone, delivery address/area, default product (products-API dropdown, Cow/Buffalo/Mixed fallback), default quantity (litres), rate ₹/L (create-required), delivery schedule (daily/alternateDays/specificWeekdays/weekly/monthly/oneTime) with conditional weekday chips / one-time date, start date, default shift, billing-cycle override (vendor default/weekly/fifteenDays/monthly/custom), opening balance ₹, delivery notes. Payload keys mirror the website `addClient` body (`defaultQuantityMilliLitres`, `ratePaisaPerUnit`, `scheduleType`, `weekdays`, `oneTimeDate`, `scheduleStartDate`, `defaultShift`, `billingCycle`, `openingBalancePaisa`, `effectiveFrom` on rate change); the POST body is free-form per swagger.
- Tests: `test/milk_vendor_module_test.dart` passbook case rewritten (desk + Delivery Clients + Add client); suite 242/242, `flutter analyze` clean. Playwright `test_milk_vendor.py` section 7 rewritten to assert all four routes render the same desk with their titles/tabs, and the add-client form checks extended (whatsapp + schedule/shift/balance options).

## Implementation Notes (2026-12-10) — Dashboard / Vendor Desk / Punch Desk restructure

Re-aligned the three console pages with the website sources (`/src/views/milkseller/MilkVendorDashboard.tsx`, `VendorDesk.tsx` + `vendor/{Today,Clients,Bills,Rates,Settings}Tab.tsx`, `dairy/MilkSellerDesk.tsx`):
- **Dashboard** now renders the website's eight stat cards (Scheduled today / Delivered / Milk delivered / Collection value / Active clients / Open bills / Outstanding / Billed this month), the **Due today** card with pending rows + "Open Todays Schedule →", and the **Go to** grid. The old Expected/Missed/Month-to-date tiles were removed.
- **Todays Schedule** is now the five-tab Vendor Desk: Today (date chip `Today = MM/DD/YYYY`, Morning/Evening shift, Refresh, four summary chips, punch rows + Save Day), Clients / Bills / Milk & Rates reuse the standalone pages via a new `embedded` flag (body-only rendering, actions become in-tab buttons), and a new **Settings** tab (business profile + billing defaults → `PUT /v1/milk-vendor/profile`).
- **Punch Sheet** is now the four-tab Milk Seller Desk: Clients ("Delivery Clients (N)"), Deliveries (from/to date range `GET /deliveries?from&to`, entries list, **Bulk Mark Day** bulk sheet with per-client delivered/missed/holiday + mark-unlisted-as-missed), Bills (`MonthlyBillingPage` embedded — compute-a-month + Generate Bill; the client dropdown was hoisted to state fixing a never-enabled Preview/Generate bug), Analytics (reworked to the website layout: Month Liters + delivered days, Billed/Collected/Outstanding in rupees, Top clients (billed), 6-month liters trend bars).
- API params extended: `getMilkToday({date, shift})`, `getMilkDeliveries({from, to, status})`, `getMilkAnalytics({month})`.
- Standalone routes (`/milk-clients`, `/milk-bills`, `/milk-rates`, `/milk-monthly`, `/milk-analytics`) are unchanged — the same pages render with their own headers; passkey/passbook untouched.
- Tests: `test/milk_vendor_module_test.dart` dashboard/studio/punch/analytics cases rewritten for the new layouts (summary/rows mock, money/topClients/trend mock); suite 242/242, `flutter analyze` clean. Playwright `test_milk_vendor.py` rewritten.

## Implementation Notes (2026-12-09)

- **API methods MV1-MV15** in `api_service.dart` (milk block after the equipment E-block). **Infrastructure fix:** `_sendJson` had no `PATCH` case (silently fell through to GET) — added; corrections/client edits now actually PATCH.
- **Live server truths (curl-verified):** quick-login persona is **`milkSeller`** (`milkVendor` rejected; `dairyManager` token gets `FORBIDDEN_ROLE` on milk-vendor paths); `/v1/milk-vendor/*` reads on the pendingKyc dev account return **`KYC_REQUIRED`** → pages degrade to zeros/empty states with the verbatim note; **there is no `/v1/milk-vendor/analytics` route** (404) — analytics lives at `/v1/milk-seller/analytics` (200, real shape); `/v1/milk-vendor/today` works for the milkSeller role.
- **Inherited-switch-tail bugs fixed:** the equipment-owner and milk-vendor landings (template-derived) still had the stale `else if (persona.key != 'seller')` tail — switching to equipmentOwner/milkVendor/vyapari from them routed to the generic stub; both now carry the full branch set (regression: the 6-landing `equipment_owner_switch_test.dart` + this module's suites).
- **Tests:** `test/milk_vendor_landing_test.dart` (5) + `test/milk_vendor_module_test.dart` (9) — bulk-save POST body, correction PATCH body (reason-mandatory guard), calendar dots, passbook merge asserted. **Live Playwright** `test_milk_vendor.py` (16 checks ×2).
- **2026-12-09 audit closure:** full docs/09 ↔ swagger ↔ mainfeatures.md §3.6 audit — three gaps closed: client **Deactivate** action (`POST .../deactivate` with confirm dialog), bill **Share PDF** (`GET .../pdf`, ready/unavailable feedback), bill **Share Event** (`POST .../share-event {channel: whatsapp|sms|link}` sheet). Regression coverage: deactivate + share-event POST bodies asserted in `test/milk_vendor_module_test.dart`.
- Home parity: switching to Milk Vendor from ANY persona landing (farmer/WH/AMS/landlord/transporter/vyapari/equipmentOwner) closes the switcher and lands on the farmer-layout home — regression `test/milk_vendor_switch_test.dart` (7 tests; asserts the corrected `/milkSeller/activate` path). Full suite 232/232, `flutter analyze` clean.

---

## App Design & Theme

Reference images: `images_reference/app_themeimg.jpg` (clean daily-delivery card theme), `images_reference/menu/menu.png` (Diary tile — sky `#0288D1` on `#E1F5FE`). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** dairy-fresh cream/gold accents over the shared emerald brand header; morning/evening session toggle chips.
- **Today screen:** punch-sheet list — client avatar, name, milk-type chip (Cow / Buffalo), litre stepper, one-tap row save; `Save Day →` emerald gradient bulk CTA (idempotent).
- **Clients:** list rows with pause/resume pills; calendar view with green delivery dots and rose missed-day dots.
- **Bills & passbook:** bill cards with month header, litre total, amount in green bold, `Share PDF` / `Share Link` row actions; customer passbook mirrors the `userprofile/user_profile.png` list-row style.
- **Rates:** append-only rate-rule cards with effective-from chips; correction entries flagged with amber `Corrected` pill and mandatory-reason note.
- **Analytics:** delivery trend mini-charts in emerald; collection vs payment summary tiles in pastel squares.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.6)

The web **Milk Vendor / Doodh Vala** menu defines the active options — mobile persona grid mirrors it, grouped in the same two desks:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/milkSeller/dashboard` | Dashboard |
| **Vendor Desk:** Todays Schedule — daily delivery run | `/milkSeller/vendor` | Today's Schedule (tile to be renamed "Todays Schedule" per `docs/13`) |
| **Vendor Desk:** Clients management | `/milkSeller/vendor/clients` | Clients |
| **Vendor Desk:** Bills & Payments | `/milkSeller/vendor/bills` | Bills & Payments |
| **Vendor Desk:** Milk & Rates configuration | `/milkSeller/vendor/rates` | Milk and Rates |
| **Punch Sheet Desk:** Punch Sheet — daily delivery punching | `/milkSeller/punch` | Punch Sheet |
| **Punch Sheet Desk:** Customer Passbook | `/milkSeller/clients` | Customer Passbook |
| **Punch Sheet Desk:** Monthly Billing & Pay | `/milkSeller/bills` | Monthly Billing and Pay |
| **Punch Sheet Desk:** Delivery Analytics | `/milkSeller/analytics` | Delivery Analytics |

Public surface (§2.4): shared **Milk Bill** link `/public/milk-bills/:token` (no login) — matches `GET /v1/public/milk-bills/{token}`. Persona label: **Milk Vendor / Doodh Vala** (`milkSeller` view; server profile type `dairyManager` — see `docs/00` mapping).

Theme: dairy cream/gold + emerald, matching the web's `harvest` accents on the shared shell.
