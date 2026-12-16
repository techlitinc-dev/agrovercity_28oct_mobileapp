# Backend Persona Removal — Handover Summary for the Backend/Website Team

**Date:** 2026-12-16
**Prepared by:** Mobile app team (Agrovercity Flutter app)
**Audience:** Backend team (`:8000`) + Website team
**Related:** `docs/gapmodule0.md` §F (authoritative spec), `mainfeatures.md` §1

---

## 1. Background

The mobile app team audited which personas the backend actually supports, to clean up personas that exist in the backend but are **not product personas**. Method: live probes of `POST /v1/auth/quick-login` against `http://65.20.92.22:8000` for every key recognized by the website's `src/lib/personas.ts` alias table, cross-checked against the swagger path inventory and `mainfeatures.md`.

## 2. Finding — the backend recognizes 20 personas

**9 finalized v1 product personas (KEEP, untouched):**

| # | Persona | Backend key |
|---|---------|-------------|
| 1 | Farmer / Kisan | `farmer` |
| 2 | Farm Landlord | `landlord` |
| 3 | Transporter | `transporter` |
| 4 | Agri Vyapari | `seller` |
| 5 | Equipment Owner | `equipmentOwner` |
| 6 | Milk Vendor | `milkSeller` |
| 7 | Woman Hub | `womenHub` |
| 8 | Agri Market Seller | `agriMarketSeller` |
| 9 | Gurukul Instructor | `instructor` |

**11 backend-only personas (REMOVE — decision made 2026-12-16):**

| Key | Dev account | API family |
|---|---|---|
| `broker` | dev-persona-broker | `/v1/broker/*` — **KEEP THE API, see §4** |
| `dairyManager` | dev-persona-dairyManager | `/v1/dairy-manager/*`, `/v1/dairy/*` |
| `vet` | dev-persona-vet | `/v1/vets/*`, `/v1/livestock/vet/*` |
| `fpoManager` | dev-persona-fpoManager | `/v1/fpo/*` |
| `exporter` | dev-persona-exporter | `/v1/exporter/*` |
| `directBuyer` | dev-persona-directBuyer | (alias-level key) |
| `bankManager` | dev-persona-bankManager | `/v1/bank-accounts/*` |
| `insuranceProvider` | dev-persona-insuranceProvider | `/v1/insurance/*` |
| `coldStorageProvider` | dev-persona-coldStorageProvider | `/v1/post-harvest/cold-storage/*` |
| `gaushalaManager` | dev-persona-gaushalaManager | `/v1/gaushalas/*`, `/v1/livestock/gaushala/*` |
| `nursery` | dev-persona-nursery | `/v1/nursery/*` |

All 11 were verified live: each currently mints a valid JWT via quick-login. `superadmin`/`admin` are **not** quick-login personas (admin = phone + MPIN login) and stay as-is.

## 3. What to remove (backend + website)

1. **Backend:** remove the 11 keys above from the quick-login allowlist, the persona/role normalizer, any registration persona list, and the dev-account seed data (`dev-persona-<key>` accounts).
2. **Website:** remove the same 11 keys (and their alias spellings) from `src/lib/personas.ts` `PERSONA_ALIASES` — e.g. `broker`, `dairyManager`/`dairymanager`, `vet`, `fpoManager`/`fpomanager`, `exporter`, `directBuyer`/`directbuyer`, `bankManager`/`bankmanager`, `insuranceProvider`/`insuranceprovider`, `coldStorageProvider`/`coldstorage`…, `gaushalaManager`/`gaushalamanager`, `nursery`/`plant_nursery`/`plant nursery`.

## 4. DO NOT DELETE — Tier-1 load-bearing surface

- **All 9 Tier-1 API families** (farmer/advisory/market, land, transport, demands/offers, equipment, milk-seller, women, marketplace, courses/teachers).
- **`/v1/broker/*` (23 paths)** — despite the name, this is the **live API family of the Tier-1 "Agri Vyapari" module**: dashboard, trust-tier, commissions, settlements, leads, deals, chat-room. The mobile app calls it from `lib/services/api_service.dart:6231-6384`, and the backend role/profile-type name `broker` is what vyapari users actually carry — the admin panel maps `agriVyapari → "broker"`. Removing the **login persona** `broker` is requested; removing the **`broker` role, profile type, or API family** would break the vyapari persona in both app and admin panel.
- Note (pre-existing, out of scope here): `/v1/broker/*` currently 403s `seller`-role quick-login tokens (`FORBIDDEN_ROLE`) while the app's vyapari module reads it — worth a separate look at whether vyapari users should carry the `broker` role.

## 5. Phase 2 — retiring the unused API families (later, with a website check)

The mobile app references **none** of the 10 non-broker families (grep-verified). Before the backend deletes any of them, the **website team must confirm per family** whether these user-facing surfaces are live on the web (they look like services any user can consume): dairy (`dairy-manager`, `dairy`), vets (`vets`, `livestock/vet`), FPO (`fpo`), exporter RFQs, bank accounts, insurance policies, cold-storage booking, gaushala, nursery. Delete only families confirmed unused by **both** frontends.

## 6. Impact statement

- **Mobile app:** no changes needed — it ships none of the 11 personas (verified). Its `broker → seller` label alias stays as a legacy-data safeguard.
- **Admin gateway (this repo's `superadmin_gateway`):** no changes — every `broker` string there is the vyapari profile-type mapping (Tier-1). Warning: do **not** "clean up" those mappings.
- **No user data migration is expected**: these keys exist only as dev/demo accounts; no production registration flow offers them (registration persona list = the 9).

## 7. Evidence

- Quick-login probes run 2026-12-16 against `http://65.20.92.22:8000/v1/auth/quick-login` (11 accepted / `vyapari`, `superadmin`, `admin` correctly rejected).
- API-family path counts from the live swagger (`/openapi.json`).
- App usage grep over `lib/` (only `/v1/broker/*` matched).
- Full spec with per-key detail: **`docs/gapmodule0.md` §F** in the mobile repo (`github.com/techlitinc-dev/agrovercity_28oct_mobileapp`, commit `3f1b063`).
