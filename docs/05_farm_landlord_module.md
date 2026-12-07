# 05. Farm Landlord Module (persona key: `landlord`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Farm Landlord console (`/landlord*` — Dashboard, Post Land Request, Land Verification, Requirement Requests, My Connections) must be mirrored 1:1 — verbatim labels per `docs/13` §3, same dialogs and API calls. Scope = `mainfeatures.md` §3.2.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §3 (verbatim, as-is); the app renders these labels.

---

- [~] **Dashboard** — `GET /v1/land/summary`, `GET /v1/land/analytics`, `GET /v1/land/rent/dues`, `GET /v1/land/profit-dashboard`
- [~] **Post Land Request** — `POST/GET /v1/land/listings`, `GET /v1/land/listings/mine`, `PUT/DELETE /v1/land/listings/{listing_id}`, `POST /v1/land/listings/{listing_id}/photos`, `PUT /v1/land/listings/{listing_id}/availability`, `GET /v1/land/price-suggestion`
- [~] **Land Verification** — `POST /v1/land/listings/{listing_id}/documents`, `POST /v1/land/listings/{listing_id}/verify-documents`, `GET /v1/land-records/search`
- [~] **Requirement Requests** — `GET /v1/land/requirements/browse`, `POST /v1/land/requirements/{requirement_id}/respond`, `GET/POST /v1/land/lease-requests`, `POST /v1/land/lease-requests/{request_id}/accept|reject|counter`
- [~] **My Connections** — `GET /v1/land/leads`, `POST /v1/land/leads/{lead_id}/status`, `POST /v1/land/leases/{lease_id}/chat-room`
- Lease lifecycle (supporting): `GET/POST /v1/land/leases`, `POST .../esign`, `POST .../escrow/fund`, `GET/POST .../milestones`, `POST .../milestones/{index}/release`, `POST .../renew`, `POST .../terminate`, `GET .../ledger`, `POST .../disputes`, `GET /v1/land/settlements`, `GET /v1/land/rent-payments/{payment_id}/receipt`

---

## App Design & Theme

Reference images: `images_reference/menu/menu.png` (7/12 Land Records tile — teal `#00897B` on `#E0F2F1`), `images_reference/app_themeimg.jpg`. Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** teal accent (`#00897B` / `#E0F2F1`) for land listings, verification badges and lease actions; shared emerald brand header.
- **Listings:** white rounded cards — land photo, survey/gat number chip, acres, price per acre, availability pill (green = available, amber = leased), `Verified` teal badge after document verification.
- **Post land / requirement forms:** registration-wizard card style — rounded outlined fields with pastel leading icons, emerald gradient submit (`Post Listing →`).
- **Lease flow:** step indicator chips (`1. Request → 2. E-sign → 3. Escrow → 4. Active`) reused from the registration wizard; emerald gradient CTAs (`Send Request →`, `Fund Escrow →`).
- **Records & receipts:** 7/12 extract card and rent-receipt rows with PDF download action (list-row style from `userprofile/user_profile.png`).

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.2)

The web **Farm Landlord** menu defines the active options — mobile persona grid mirrors it:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/landlord` | Dashboard |
| Post Land Request — land listings management | `/landlord/listings` | Post Land Request |
| Land Verification — verification flow for plots | `/landlord/verification` | Land Verification |
| Requirement Requests — incoming tenant/farmer requests | `/landlord/requests` | Requirement Requests |
| My Connections — leasing connections | `/landlord/connections` | My Connections |

The lease-lifecycle endpoints in the checklist above back these five screens (listing detail `/landlord/listings/:id`, lease detail `/landlord/leases/:id` are reached from within them, not separate menu entries).

Theme: teal accent (`#00897B` / `#E0F2F1`) — matches the 7/12 Land Records tile in `images_reference/menu/menu.png`.
