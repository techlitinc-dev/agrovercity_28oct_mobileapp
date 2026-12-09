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

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §7 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `MilkDashboardPage`: expected/delivered/missed tiles, month-to-date card, clients card, KYC degrade note — `GET /v1/milk-vendor/today` (MV1), `GET /v1/milk-seller/analytics` (MV2)
- [x] **Todays Schedule** (verbatim label) — `TodaysSchedulePage`: client punch rows (milk-type chip + 0.5 L stepper), per-row save, idempotent `Save Day →` bulk CTA — `GET /today?date=`, `POST /deliveries`, `POST /deliveries/bulk` (MV7-MV9)
- [x] **Clients** — `MilkClientsPage`: add/edit, pause/resume, **deactivate (confirm dialog)**, delivery-calendar sheet (green delivered / rose missed dots) — `GET|POST /clients`, `PATCH /clients/{id}`, `.../pause|resume|deactivate`, `.../calendar` (MV4-MV6)
- [x] **Bills & Payments** — `MilkBillsPage`: bills tab (Share Link / **Share PDF** / **Share Event** (WhatsApp/SMS/Link channels) / revise / cancel) + payments tab (record, void) — `GET /bills`, `POST /bills/preview`, `.../share-link|revise|cancel`, `GET /bills/{id}/pdf`, `POST .../share-event`, `GET|POST /payments`, `.../void` (MV10-MV13, MV12b)
- [x] **Milk and Rates** — `MilkAndRatesPage`: products tab + append-only rate rules with effective-from chips — `GET|POST /products`, `PATCH /products/{id}`, `GET|POST /rates` (MV14-MV15)
- [x] **Punch Sheet** — `MilkPunchSheetPage`: date pager, per-client rows, corrections with MANDATORY reason + amber `Corrected` pill — `GET|POST /deliveries`, bulk, `PATCH /deliveries/{id}` (MV7-MV9)
- [x] **Customer Passbook** — `CustomerPassbookPage`: client picker + merged deliveries/payments ledger (newest first) — `deliveries?clientId=`, `payments?clientId=` (MV8, MV12); public bill link `GET /v1/public/milk-bills/{token}` stays server-side
- [x] **Monthly Billing and Pay** — `MonthlyBillingPage`: compute-a-month (preview → generate) + generated bills with share/cancel — `POST /bills/preview`, `POST /bills` (MV11)
- [x] **Delivery Analytics** — `MilkAnalyticsPage`: collection-vs-payment tiles + client summary — `GET /v1/milk-seller/analytics` (MV2)

---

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
