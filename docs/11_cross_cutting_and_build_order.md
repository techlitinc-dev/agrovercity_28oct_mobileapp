# 11. Cross-cutting & Suggested Build Order

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

Shared by multiple modules (see files `00`–`10` for per-module detail). **Feature/page labels are canonical per `docs/13_web_canonical_labels.md` (website `navItems.ts` verbatim) — mandatory for all app UI.**

---

## Scope & Parity Policy (Dec-2026 — mandatory, governs every module doc)

1. **Total web parity is the target.** The app must implement **every page, tab, option, dialog and flow** of the Agrovercity website (`http://65.20.92.22:5173`) — same structure, same labels (verbatim, `docs/13`), same API calls (swagger `http://65.20.92.22:8000/docs#/`). The farmer module (`02`) is the reference implementation of this bar.
2. **`mainfeatures.md` is the scoping source of truth** (its inclusion rule: a feature is listed iff it is active on the website frontend):
   - **In scope:** §1 (the 9 finalized personas), §2 (common features: account & access, global app shell, ecosystem hubs, public/pre-login) and §3 (persona-specific features) — each and every listed item is to be implemented in the app.
   - **Out of scope:** §4 appendix surfaces (Plant Nursery `/nursery`, Agri Exporter `/exporter`, Industrial / Direct Buyer `/directbuyer`, Gaushala Manager, Cold Storage Provider, Vet / Bank Loan / Crop Insurance desks) — active on the web but **not** in the finalized 9-persona scope, so **not implemented in the app**. Superadmin console and Agri Broker are inactive even on the web. *(2026-12-14 note: a separate deployed **Superadmin Gateway** panel at `:5272` is live for ops — it is not an app surface; its integration gap — empty views despite working app CRUD — is diagnosed with a server-side fix package in `docs/14_superadmin_gateway.md`.)*
   - **Excluded by explicit product decision (though web-active):** the farmer routed extras — **Agri Export desk** (`/farmer/export/*`), **Post to Buyers** (`/farmer/post-to-buyers`), **Coins page** (`/farmer/coins`) — removed from the app; the cockpit **Coins & Rewards** card stays as a display-only live balance.
3. **Canonical persona IDs** (web `personas.ts`, `mainfeatures.md` §1): `farmer`, `landlord`, `transporter`, `seller` (= Agri Vyapari), `equipmentOwner`, `milkSeller`, `womenHub`, `agriMarketSeller`, `instructor`. App-side key mismatches (`womenShg`, `milkVendor`, `vyapari`→broker, missing `agriMarketSeller`) are tracked as gaps in `gapmodule0.md`.
4. **Every tab and option inside a web page is part of parity** — e.g. Rent Land = Find Farm Land + My Land Requests with all filters/dialogs; Book Vehicle = 3 option cards + trips/requirements/templates sections. Rebuilding a page means mirroring all of them, not a subset.

---


## Cross-cutting (used by multiple modules)

- Chat rooms: `POST /v1/broker/deals/{deal_id}/chat-room`, `POST /v1/land/leases/{lease_id}/chat-room`, `GET /v1/equipment/bookings/{booking_id}/chat-room`, `GET /v1/dairy/purchases/{purchase_id}/chat-room`
- Contracts / e-sign: `/v1/contracts/{contract_id}/accept`, `POST /v1/land/leases/{lease_id}/esign`, `POST /v1/equipment/bookings/{booking_id}/contract/esign`, `POST /v1/dairy/purchases/{purchase_id}/contract/esign`
- Receipts / PDFs: payments, land rent, seller invoices, milk bills, equipment invoices (listed per module)
- Disputes: farmer deals, broker deals, equipment bookings, land leases (listed per module)

## Suggested build order

1. **Foundation:** real auth token per persona + `GET /v1/users/me/dashboard/{profile_type}` for each persona dashboard tile.
2. **Milk Vendor** (self-contained `/v1/milk-vendor/*`, clear screens: today → punch → bills → payments).
3. **Farm Landlord** (`/v1/land/*` listings → requirements → lease requests).
4. **Agri Vyapari** (`/v1/broker/*` + market lots browse + mandi vyapari-rates).
5. ~~**Farmer stubs**~~ **Done (2026-12):** all 11 farmer-menu features are dedicated pages in `lib/screens/farmer/` (Rent Machinery, Book Vehicle, Vyapari Requirements, Rent Land, My Connections + the 6 core services) with full web parity. The web's routed extras (Agri Export desk, Post to Buyers, Coins) are intentionally **not** in the app — they are outside the web Farmer Menu. See `02_farmer_module.md` for the farmer-facing endpoint corrections (`/v1/demands/*`, `/v1/land/listings`, `/v1/leads`).
6. **Agri Market Seller** (`/v1/seller/*`).
7. **Woman Hub** (`/v1/women/*` + `/v1/women-hub/*`).
8. **Transporter & Gurukul Instructor** (`/v1/transport/*`, `/v1/courses*`).
9. **Wire real data** into existing mock-backed common screens (payments, ratings, saved/following, AI Analysis, Climate — canonical labels per `docs/13`).

---

## App Design & Theme

Cross-cutting UI follows the shared patterns in `docs/12_app_design_theme.md` (derived from `images_reference/`):

- **Chat rooms:** bottom-sheet thread with drag handle; rounded bubbles (own = mint `#EAF7EE`, other = white); timestamp captions; rounded input with green send button; counterparty avatar in header.
- **Contracts / e-sign:** document card with PDF preview row (list-row style from `userprofile/user_profile.png`); `Sign Contract →` emerald gradient pill; signed state gets green `✓ Signed` pill.
- **Receipts / PDFs:** list-row pattern — pastel icon square, label, chevron/download action; share via system sheet.
- **Disputes:** rose accent cards (`#FCEEEF` / `#C2185B`) with status pill and timeline; raise-dispute CTA as rose-outlined button to avoid clashing with primary green actions.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §2)

Cross-cutting web features every mobile module reuses (emerald `agri` theme, Inter + Noto Sans Devanagari):

- **Chat:** `/chat` page + chat alerts + floating **AI Chatbot drawer** — mirrors the chat-room endpoints below.
- **KYC:** DigiLocker flow + KYC status page + **KycNudgeModal** — mobile KYC card flow (see `docs/00`).
- **Notifications:** Notification Center popup + `/notifications` inbox — bell with unread badge (already in mobile headers).
- **Public surfaces (§2.4):** landing page, legal pages, public **Milk Bill** (`/public/milk-bills/:token`), **Track Delivery** (`/track/:token`).
- **Billing / Support / Settings / Profile / Address Book:** `/billing`, `/support`, `/settings`, `/profile`, `/profile/addresses` — app-shell pages behind the profile screen.
- **Bottom Navigation (web mobile):** Home · Mandi · Trade · Market · Kisan AI — web tab set; the mobile app keeps its sculpted Switch Persona | AI Bot FAB | All Tools bar per `images_reference/farmer_personna/`.
- **Language selector:** 9 languages on web (mobile ships EN/HI/MR — parity target).

## Finalized persona roster (canonical, `mainfeatures.md` §1)

| # | Persona | ID | Module doc |
| :--- | :--- | :--- | :--- |
| 1 | Farmer / Kisan 🌾 | `farmer` | `02_farmer_module.md` |
| 2 | Farm Landlord 🏡 | `landlord` | `05_farm_landlord_module.md` |
| 3 | Transporter / Gadi 🚚 | `transporter` | `06_transporter_module.md` |
| 4 | Agri Vyapari 🏪 | `seller` | `07_agri_vyapari_module.md` |
| 5 | Equipment Owner 🚜 | `equipmentOwner` | `08_equipment_owner_module.md` |
| 6 | Milk Vendor / Doodh Vala 🫗 | `milkSeller` | `09_milk_vendor_module.md` |
| 7 | Woman Hub 🪔 | `womenHub` | `03_woman_hub_module.md` |
| 8 | Agri Market Seller 🛍️ | `agriMarketSeller` | `04_agri_market_seller_module.md` |
| 9 | Gurukul Instructor 🎓 | `instructor` | `10_gurukul_instructor_module.md` |

Explicitly **not active** on the frontend (`mainfeatures.md` §4): Superadmin console and Agri Broker — routes not registered. Nursery, Exporter, Direct Buyer, Gaushala and Cold Storage surfaces exist in the web frontend but are **outside the finalized 9-persona scope** and are not tracked in these docs.
