# 14. Superadmin Gateway Integration (panel `65.20.92.22:5272` ↔ backend `:8000`)

> **Status (2026-12-14):** user report "app CRUD works but data is not shown on the
> superadmin panel" — **diagnosed and resolved** (with one deployment-side caveat,
> §5). The gateway source lives in
> `git@github.com:techlitinc-dev/AGROVERCITY_27-11-2026_SUPERADMIN.git` (cloned at
> `../superadmin_gateway` next to this app). The app itself needed **no changes**.

Backend base: `http://65.20.92.22:8000` · Swagger: `/docs#/` · OpenAPI: `/openapi.json`
Panel: `http://65.20.92.22:5272` · Gateway OpenAPI: `:5272/openapi.json`
("Agrovercity Superadmin Gateway" v0.1.0 — FastAPI; gateway repo `backend/app/`).

---

## 1. Architecture (verified live, revising the initial hypothesis)

```
Flutter app ──/v1/*──▶ :8000  (single source of truth — ALL user CRUD lands here)
Superadmin panel :5272 (FastAPI gateway, backend/app/)
   login: POST /api/auth/login-email — verified locally against ADMIN_EMAIL/ADMIN_PASSWORD
          (env; defaults admin@gmail.com/admin, credentials-file override), then the gateway
          EXCHANGES the seeded upstream service account (UPSTREAM_SERVICE_PHONE
          +919000000001 / MPIN 1234 → :8000 POST /v1/auth/login) and returns that TokenPair
   reads: every /api/* router forwards the caller's Authorization to :8000 /v1/admin/*
          (app/upstream.py pass_through_headers) — the gateway holds no user data of its own
```

- `GET :5272/api/health` → `{"status":"ok","upstream":"http://65.20.92.22:8000"}`.
- The seeded service account EXISTS on `:8000` — `admin-super`, `isAdmin: true`,
  `adminRole: superadmin` (login verified 200).
- `:8000/v1/admin/*` is role-gated: user tokens → `401 ADMIN_REQUIRED`; the service
  token → real data (`/v1/admin/overview`: 28 active users, persona breakdown).
- Deployed panel login with the default creds returns 200 (verified once) — operators
  can log in; the exchange supplies a fresh upstream session.

## 2. Root causes of the "empty panel" report (three, ranked)

1. **Expired mid-session token with no SPA refresh (the actual panel bug — FIXED in the
   gateway repo).** `superadmin/src/lib/api.ts` `request()` threw on any 401 without
   renewing; only the bootstrap (page load) refreshed. After the upstream access token
   expired, every view 401'd ("Session expired. Please sign in again.") and rendered its
   empty/error state until a manual reload. **Fix:** single-flight refresh-and-retry on
   401 inside `request()` (one retry with the renewed token, then `clearSession()`).
2. **Genuinely empty collections upstream.** Sections like Equipment, Vyapari
   Requirements, Marketplace Products, KYC Queue read `:8000` collections that have NO
   successful writes yet — those write paths are **KYC-gated server-side**
   (`403 KYC_REQUIRED` on `POST /v1/equipment`, `POST /v1/demands` — curl-verified), so
   unverified/demo accounts can never populate them. Data written by verified accounts
   shows up immediately (see §3).
3. **Gateway stats path bug (minor — FIXED in the gateway repo).**
   `backend/app/routers/users.py` called `/api/v1/admin/users/stats` (wrong prefix;
   every other upstream call uses `/v1/...`). The call always failed and the endpoint
   silently degraded to `{}` + the computed `kycVerifiedPct`. Fixed to
   `/v1/admin/users/stats` (+ matching test fixture in `backend/tests/conftest.py`).
   Note: even the corrected path 404s upstream today ("user not found") — the graceful
   degradation now does the real work; flagged for the backend team.

## 3. End-to-end proof that the pipeline is healthy (2026-12-14, live)

| Step | Result |
| :--- | :--- |
| `POST :8000/v1/courses` (instructor quick-login token, the app's write path) | 201, course id returned |
| `GET :8000/v1/admin/gurukul/courses` (service token) | **row visible** |
| `GET :5272/api/personas/gurukul-instructor/course-builder` | **total: 1, row visible** |
| `DELETE :8000/v1/courses/{id}` | 204 → admin total back to 0 (deletes propagate) |
| `POST :8000/v1/women/businesses` (app path) → `:5272/api/personas/women-hub/businesses` | 201 → **admin + gateway rows: 1**; delete → 0 |
| `POST :5272/api/auth/login-email` (deployed, default creds) | 200, superadmin session |
| `GET :5272/api/{dashboard/kpis,users,users/stats,personas/farmer/overview}` with that session | all 200 with real data |

App write → `:8000` → admin read → gateway → panel: **confirmed for create, read and
delete.** Anything a KYC-verified user creates in the app appears on the panel.

## 4. Fixes applied (in the gateway repo, `../superadmin_gateway`)

1. `superadmin/src/lib/api.ts` — 401 → `tryRefreshSession()` (single-flight
   `/api/auth/refresh`) → one automatic retry; `clearSession()` when unrecoverable.
2. `backend/app/routers/users.py` — stats path `/api/v1/...` → `/v1/...`;
   `backend/tests/conftest.py` fixture updated to match.

**Verification:** gateway backend pytest — 229 passed, 6 failed — **failure list
identical to the pristine clone** (pre-existing, unrelated: 3 SPA-static tests need a
built `dist/`, plus `test_customer_passbook_view`, `test_women_hub_overview_kpis`,
`test_mandi_prices_view` — server-side mock mismatches, flagged not fixed). SPA
`tsc && vite build` clean. Local gateway run against the real `:8000` upstream: login →
superadmin session, persona + dashboard + stats reads 200, refresh flow 200.

## 5. Deployment caveat (important)

The deployed `:5272` gateway is **ahead of the pushed repo**: its dashboard reports
`users.total: 28` (overview-style aggregation) while repo HEAD's `dashboard.py` counts
the paged `/v1/admin/users` list (3 rows on the same upstream, minutes apart), and its
farmer overview shows richer KPIs (17 vs 1). Only `main` exists on the remote
(HEAD 468e2ca, 2026-12-04) — the server has **unpushed changes**. Before redeploying:

1. Pull/commit the server's gateway working tree (or push the newer code to GitHub),
2. apply the two fixes from §4 on top (watch `api.ts` — the server copy may differ),
3. redeploy per `scripts/rebuild-run.sh`, then re-run the §3 checks.

Also flagged for the backend team: `:8000/v1/admin/users/stats` 404s ("user not found")
even for the superadmin token.

**2026-12-14 (2) — follow-up: "add crop" missing here (farmer-app side, fixed).**
The farmer app's `addMyCropCycle` POSTed to read-only `/v1/farmer/crops` (405), swallowed
the error and faked a local crop — so crop cycles never reached `:8000` and could never
appear under this panel's Farmer view (`cropsRegistered` / crop-cycle rows). Fixed in the
app: adds now go through `POST /v1/advisory/crop-plan/confirm` and land in
`GET /v1/admin/crop-cycles` (live-verified, probe cleaned up). No gateway change needed —
this panel already reads the right collection. Backend gap recorded in `gapmodule0.md` #16
(`POST/DELETE /v1/farmer/crops` unsupported).
