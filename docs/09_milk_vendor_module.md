# 09. Milk Vendor Module (persona key: `milkSeller` — canonical web ID per `mainfeatures.md` §1; the app roster currently uses `milkVendor`, see `gapmodule0.md`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Milk Vendor console (`/milkVendor*` — Dashboard, Vendor Desk: Today's Schedule / Clients / Bills & Payments / Milk & Rates, Punch Sheet Desk: Punch Sheet / Customer Passbook / Monthly Billing & Pay / Delivery Analytics) must be mirrored 1:1 — verbatim labels per `docs/13` (incl. "Todays Schedule" as-is), same dialogs and API calls. Scope = `mainfeatures.md` §3.6.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: stub grid in `lib/screens/persona_landing_screen.dart`. All under `/v1/milk-vendor/*`.

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §7 (verbatim, as-is); the app renders these labels.

---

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
