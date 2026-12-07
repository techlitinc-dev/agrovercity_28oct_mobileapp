# 07. Agri Vyapari Module (persona key: `seller` — canonical web ID for Agri Vyapari per `mainfeatures.md` §1; the app roster's `vyapari` key currently maps to the removed v2 `broker` persona, see `gapmodule0.md`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Agri Vyapari console (`/vyapari*` — Dashboard, Find Produce, Post Requirement, My Connections, Mandi Prices, Profile & Verification) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.4.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §5 (verbatim, as-is); the app renders these labels.

---

- [~] **Dashboard** — `GET /v1/broker/dashboard`, `GET /v1/broker/trust-tier`, `GET /v1/broker/commissions`, `GET /v1/broker/settlements`
- [~] **Find Produce** — `GET /v1/market/lots/browse`, `GET /v1/market/lots/{lot_id}`, `GET /v1/market/lots/{lot_id}/offers`, `POST /v1/offers/{offer_id}/accept`
- [~] **Post Requirement** — `POST/GET /v1/broker/buyer-requirements`, `POST /v1/broker/buyer-requirements/{requirement_id}/respond`
- [~] **My Connections** — `GET/POST /v1/broker/leads`, `PUT/DELETE /v1/broker/leads/{lead_id}`, `GET /v1/broker/deals`, `POST /v1/broker/deals/{deal_id}/chat-room`
- [~] **Mandi Prices** — `GET /v1/mandi/vyapari-rates`, `GET /v1/mandi/live`, `GET /v1/mandi/prices`, `GET /v1/mandi/compare`, `GET /v1/mandi/analytics/movers`
- [~] **Profile & Verification** — seller profile + common KYC (`/v1/kyc/*`)
- Deal lifecycle (supporting): `POST/GET /v1/broker/deals`, `GET/PUT/DELETE /v1/broker/deals/{deal_id}`, `POST .../milestones`, `POST .../payment-capture`, `POST .../release-payout`, `GET .../contract`, `GET .../receipt`, `POST .../disputes`

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Vyapari persona tile — amber `#F57C00` on `#FFF3E0`), `images_reference/menu/menu.png` (mandi gold `#FFF8E1` / `#FFA000`, ads lavender). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** amber accent for deals and commissions; mandi screens reuse the gold live-price language (Coins & Rewards / Mandi tiles); shared emerald brand header.
- **Find Produce:** lot cards — crop image, quantity (qtl), grade chip, reserve price, highest bid in green bold, escrow badge, `Place Offer →` emerald gradient CTA.
- **Post Requirement:** registration-card style form — rounded fields, step chips (quantity → price → delivery window).
- **Deals:** milestone timeline with green completed / amber pending dots; commission summary card; receipt rows with PDF download (list-row style from `userprofile/user_profile.png`).
- **Mandi Prices:** same live-price board as the farmer module — modal rate in green bold, min/max range pills, arrival volumes, commodity filter chips, government-verified banner.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.4)

The web **Agri Vyapari** menu defines the active options — mobile persona grid mirrors it:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/seller` | Dashboard |
| Find Produce — farmer lot discovery | `/seller/lots` | Find Produce |
| Post Requirement — demands manager | `/seller/demands` | Post Requirement |
| My Connections | `/seller/connections` | My Connections |
| Mandi Prices — rates board | `/seller/rates` | Mandi Prices (vyapari rates) |
| Profile & Verification | `/seller/profile` | Profile & Verification (target tile) |

The deal-lifecycle endpoints in the checklist above back these screens (reached in-flow, not separate menu entries).

Note: the web distinguishes **seller** (Agri Vyapari, this module) from **agriMarketSeller** (shop retail, `docs/04`). Server maps app key `vyapari` → `broker` for profile link/activate/dashboard (see `docs/00` implementation notes).

Theme: amber accent (`#F57C00` / `#FFF3E0`) per the Vyapari persona tile in `images_reference/profile_switch/profile_switch.png`.
