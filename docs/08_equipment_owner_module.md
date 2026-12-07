# 08. Equipment Owner Module (persona key: `equipmentOwner`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Equipment Owner console (`/equipment*` — Dashboard, My Equipment, Equipment Schedule, Booking Request (singular, verbatim), Progress Status) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.5.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §6 (verbatim, as-is); the app renders these labels.

---

- [~] **Dashboard** — `GET /v1/equipment/owner/dashboard`, `GET /v1/equipment/owner/analytics`, `GET /v1/equipment/owner/maintenance`
- [~] **My Equipment** — `GET/POST /v1/equipment`, `PUT /v1/equipment/{equipment_id}`, `PUT /v1/equipment/{equipment_id}/pricing-rules`, `GET /v1/equipment/owner/fleet`
- [~] **Equipment Schedule** — `GET /v1/equipment/{equipment_id}/slots`, availability via pricing-rules/slots
- [~] **Booking Request** — `GET /v1/equipment/owner/requests`, `GET /v1/equipment/bookings/pending`, `POST /v1/equipment/bookings/{booking_id}/approve`, `POST .../reject`, `POST .../counter`, `GET /v1/equipment/my-bookings`
- [~] **Progress Status** — `GET/POST /v1/equipment/bookings/{booking_id}/execution`, `POST .../check-in`, `GET .../invoice`, `POST .../payments`, `GET .../contract/pdf`, `POST .../disputes`
- Supporting: damage claims `GET/POST /v1/equipment/owner/damage-claims`, `POST .../resolve`; TDS `GET /v1/equipment/owner/tds-statements`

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
