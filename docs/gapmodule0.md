# Gap Analysis — Module 00 (Auth, Registration & Persona Management)

> **Date:** 2026-12-01
> **Analyzed document:** `docs/00_auth_registration_persona_management.md` (incl. Implementation Notes 2026-11-28 + 2026-12-01, commit `ca0d240`)
> **Scope reference:** `mainfeatures.md` §1 (finalized 9 personas), §2.1 (Account & Access), §2.4 (Public / Pre-login) — governed by the Dec-2026 **Scope & Parity Policy** in `docs/11_cross_cutting_and_build_order.md` (every web page/tab/option in scope per `mainfeatures.md` §1–§3; §4 appendix surfaces excluded; canonical persona IDs: `farmer`, `landlord`, `transporter`, `seller`, `equipmentOwner`, `milkSeller`, `womenHub`, `agriMarketSeller`, `instructor`)
> **Code verified:** `lib/models/persona_option.dart`, `lib/services/api_service.dart`, `lib/services/storage_service.dart`, `lib/screens/registration_wizard_screen.dart`, `lib/widgets/profile_switcher_sheet.dart`, `lib/l10n/auth_strings.dart`
> **Verification run for this analysis:** `flutter analyze` → **No issues found** (12.2s, 2026-12-01)

**Severity legend:** 🔴 high (user-facing / blocks a finalized persona) · 🟡 medium (partial feature or risk) · 🟢 low (polish / docs)

---

## Gap Summary

| # | Gap | Severity | Area |
|---|-----|----------|------|
| 1 | `agriMarketSeller` persona missing from the app | 🔴 | Persona roster — **✅ fixed 2026-12-04** (persona + 12-tile menu + 12 pages, docs/04) |
| 2 | Duplicate "Vyapari" tiles (`seller` vs `vyapari`→server `broker`, a v2-removed persona) | 🔴 | Persona roster — **✅ fixed 2026-12-10** (user decision: the `vyapari`-keyed "Agri Vyapari" option deleted; `seller` titled "Vyapari" is the sole entry — switcher/registration show one vyapari tile; `broker` echo → `seller`; `docs/13` §1 note) |
| 3 | No manual persona hide / unlink UI | 🟡 | Persona lifecycle |
| 4 | Public surfaces missing: legal pages, landing page, Track Delivery, public Milk Bill | 🟡 | §2.4 parity |
| 5 | DigiLocker return path is poll-only (no deep-link callback) | 🟡 | KYC |
| 6 | pendingKyc queues: fire-and-forget, no retry / no sync-status UI / last-write-wins | 🟡 | Offline sync |
| 7 | Pending avatar stored in system temp — OS may purge before flush | 🟡 | Offline sync |
| 8 | Profile-completion meter is farmer-centric | 🟡 | Profile completion |
| 9 | `/v1/auth/register` (Firebase) implemented but unusable | 🟡 | Registration |
| 10 | `registration/complete` latency >15 s, time-boxed 12 s (ambiguous state risk) | 🟡 | Registration |
| 11 | KYC receipt upload silently skips during fresh registration | 🟡 | KYC |
| 12 | Language coverage: 3 of 9 web languages (en/hi/mr only) | 🟡 | Localization |
| 13 | "Transpoter" typo + English-only strings on 3 persona tiles | 🟢 | Localization / UI |
| 14 | Server↔app persona-name mapping is fragile (4 aliases, 2 directions) | 🟢 | Tech debt |
| 15 | `docs/summary.md` Profile Switcher section is stale (old 8-persona roster) | 🟢 | Documentation |
| 16 | Backend `/v1/farmer/crops` is read-only (GET/PATCH only — no create/delete) | 🟡 | Backend API — app-side worked around 2026-12-14: add goes through `POST /v1/advisory/crop-plan/confirm` (visible in the app AND the superadmin panel); farmer delete is a **soft delete** (`PATCH status:"deleted"`, app filters it, admin keeps the audit row); hard delete stays admin-only (`/v1/admin/crop-cycles/{id}` + `X-Audit-Reason`) |

---

## A. Persona Roster Gaps (vs `mainfeatures.md` §1 finalized 9)

### 1. 🔴 `agriMarketSeller` is not selectable in the app
Finalized persona #8 (**Agri Market Seller** 🛍️, web `/agriMarketSeller`) has **no tile** in `PersonaOption.allPersonas` (`lib/models/persona_option.dart:25`) and no activation mapping. `docs/04_agri_market_seller_module.md` documents its API family, but a user cannot register as, switch to, or activate this persona in the app.
**Action:** add tile + `serverProfileType` mapping + wizard selector entry (server type per backend contract, likely `agriMarketSeller`).

### 2. 🔴 Duplicate "Vyapari" — one tile maps to a removed persona
The switcher/wizard carry **two** trade personas:
- `seller` — titled **"Vyapari"** (`persona_option.dart`)
- `vyapari` — titled **"Agri Vyapari"** (`persona_option.dart`), normalized to server **`broker`**

On the web, finalized `seller` **is** "Agri Vyapari"; `broker` (Agri Broker / Dalal) was **pulled from v1** (`personas.ts` v2 note, `mainfeatures.md` §4). So the app ships an out-of-scope persona and a label collision that confuses which tile is the real Vyapari.
**Action:** keep one tile (`seller` → "Agri Vyapari"), drop or defer `vyapari`/broker until v2.
**✅ Fixed 2026-12-10 (user decision):** the `vyapari` option is deleted; `seller` titled **"Vyapari"** is the sole vyapari persona (the app deliberately keeps the shorter label — a noted deviation from the web "Agri Vyapari"). `findByKey('broker')` → `seller`; `appPersonaKey('broker')` → `seller'`; `serverProfileType` dropped the `vyapari` case; the activation free-text alias maps "vyapari" → `seller`. Regression: `test/persona_switch_routing_test.dart` + the switch suites.

### 3. 🟡 No manual persona hide / unlink UI
`ApiService.unlinkProfile` (`DELETE /v1/users/me/profiles/{type}`) exists but is only called programmatically (auto-linked-farmer cleanup in `kyc_pending_screen.dart` / wizard). The switcher (`profile_switcher_sheet.dart`) offers **link + activate only** — the user cannot remove or hide a persona. Web parity: settings surface hides personas via `disabledPersonas` (display switch).
**Action:** add hide/unlink affordance to the switcher or profile settings.

---

## B. Feature Gaps (web-parity scope §2.1 / §2.4)

### 4. 🟡 Public / pre-login surfaces missing
- **Legal pages** — no privacy/terms screens anywhere in `lib/` (grep-verified). Web: `/legal`.
- **Landing page** — web has a public landing; mobile boots straight to login (acceptable deviation, recorded here for completeness).
- **Track Delivery** (`/track/:token`, public) — deferred by `docs/00` to module 06, but `docs/06_transporter_module.md`'s parity table does **not** track it → currently owned by nobody.
- **Public Milk Bill** (`/public/milk-bills/:token`) — exists only as a dependency inside the `[~]` Customer Passbook stub (`docs/09`), no standalone public view.

### 5. 🟡 DigiLocker return path is poll-only
Web has `/kyc/callback`; mobile opens `authorizationUrl` in the system browser and **polls** `POST .../refresh` with a 3-minute timeout — no deep-link/universal-link back into the app. If the user lingers on the browser page past the timeout, the flow appears to fail even when verification succeeded server-side.
**Action:** app-link callback or a manual "I've completed verification — check status" button.

---

## C. Technical Debt & Risks (from the doc's own notes + code)

### 6. 🟡 pendingKyc sync queues are fire-and-forget
`flushPendingProfileUpdate()` / `flushPendingAvatar()` have **no retry/backoff** and **no user-visible pending state**; a failed flush leaves the queued payload silently stored. Conflicts resolve last-write-wins with no server-state merge.
**Action:** retry with backoff + a "profile sync pending" indicator; surface flush failures.

### 7. 🟡 Pending avatar lives in the system temp dir
`_materializeAvatar` writes to `Directory.systemTemp` — the OS may purge it before the post-KYC flush, losing the photo silently.
**Action:** store under app documents directory instead.

### 8. 🟡 Profile-completion meter is farmer-centric
`ProfileCompletion` (`profile_completion_badge.dart`) counts land area, soil type, irrigation type and active crops for **every** persona — a transporter or instructor can never meaningfully reach 100%.
**Action:** persona-aware field sets (or scope the badge to farmer-like personas).

### 9. 🟡 `/v1/auth/register` (Firebase) unusable
Implemented in `ApiService.registerWithFirebase` but the server requires a genuine Firebase `idToken`; the app depends on the OTP/onboard path. Dead code path unless Firebase is provisioned.

### 10. 🟡 `registration/complete` latency
Server success path can exceed 15 s; the app time-boxes to 12 s and treats timeout as non-fatal → the account may actually be completed while the UI proceeds as if not (mitigated by the home-screen flush safety net, but the user gets no confirmation).

### 11. 🟡 KYC receipt upload skips silently during fresh registration
`/v1/kyc/cases` requires a full token; during onboarding the receipt upload silently skips and "can be re-run later" — but nothing in the app reminds or re-triggers it.

### 12. 🟡 Language coverage: 3 of 9
Web ships a **9-language** selector (`mainfeatures.md` §2.2); `AuthStrings` covers **en/hi/mr** only. The remaining six are acknowledged in `auth_strings.dart`'s doc comment but unscheduled.

---

## D. Polish & Documentation

### 13. 🟢 Persona tile text issues
- Typo: **"Transpoter"** (title + `marathiTitle`, `persona_option.dart:38-39`) → "Transporter".
- `landlord`, `milkVendor`, `vyapari` tiles have English text in the Marathi title/subtitle fields — inconsistent with the other six tiles.

### 14. 🟢 Persona-name mapping fragility
Four server↔app aliases (`broker`↔`vyapari`, `dairyManager`↔`milkVendor`, `farmLandlord`↔`landlord`, `womenHub`↔`womenShg`) mapped by hand in `ApiService.serverProfileType` / `appPersonaKey` / `PersonaOption.findByKey`. Every new persona or endpoint must update all three places; a miss produces `INVALID_PROFILE_TYPE` / `PROFILE_NOT_LINKED`.
**Fixed 2026-12-09:** the milk-vendor mapping was also wrong — `serverProfileType('milkVendor')` returned `dairyManager`, but the server dropped the `milkVendor` quick-login persona and the milk-vendor feature paths require the **`milkSeller`** role (`dairyManager` tokens get FORBIDDEN_ROLE). Now `milkVendor→milkSeller` (+ reverse). **Fixed 2026-12-08:** two live outages traced to this — (a) `serverProfileType` was missing `womenShg→womenHub`, so linking Woman Hub returned **422 `INVALID_PROFILE_TYPE`**; (b) `switchPersona`'s fuzzy `contains('seller')` branch hijacked **`agriMarketSeller` → `seller`**, activating the wrong (Vyapari) profile so the AMS home never opened. Fix: exact app persona keys pass through `switchPersona` untouched (fuzzy mapping only for free-text aliases, `agri market` matched before `seller`) + `womenShg→womenHub` added. Regression cover: `test/persona_switch_routing_test.dart` (7 tests — activate URLs, link body, no-overflow rendering).
**Action (still open):** single shared mapping table + a test asserting round-trip for every persona.

### 15. 🟢 `docs/summary.md` switcher section is stale
The Profile Switcher table still documents the **old 8-persona roster** (incl. Customer + Nursery and a `customer` activate endpoint). Code now has the 9-tile roster (landlord/milkVendor/vyapari in; Customer/Nursery out). `docs/12` already carries the correct scope note.
**Action:** re-sync the summary table with `PersonaOption.allPersonas`.

---

## E. Verification Status (as of 2026-12-01)

| Check | Result |
|---|---|
| `flutter analyze` | ✅ **No issues found** (re-run during this analysis) |
| 6 new module-00 test suites (`auth_strings`, `land_units`, `persona_unlink`, `profile_completion`, `profile_photo`, `profile_update_queue`) | ✅ pass (per commit `ca0d240`; not re-run here) |
| Full `flutter test` (incl. pre-existing suites) | ⚠️ not re-run after `ca0d240` — recommended before sign-off |
| Live API sweep after 2026-12-01 changes (uploads, unlink, persona-setup) | ⚠️ marked "Wired" in `docs/summary.md`, **not yet "Verified Live"** like the 11-28 endpoints |
| `flutter build web --release` | ⚠️ last verified 2026-11-28; re-run recommended |

## Recommended Priority Order

1. **#1 + #2** — fix the persona roster (add `agriMarketSeller`, resolve the Vyapari duplicate) — this is the finalized-persona contract.
2. **#6 + #7** — make pendingKyc sync reliable (retry, app-documents storage, user-visible state).
3. **#4** — assign owners for Track Delivery (module 06) and public Milk Bill (module 09); add legal pages.
4. **#3 + #5** — persona hide/unlink UI; KYC deep-link return.
5. **#15 + #13** — doc re-sync and tile text cleanup (cheap).
6. Run the full test suite + live sweep for the 2026-12-01 endpoints and upgrade their status to "Verified Live".

### 16. 🟡 Backend: `/v1/farmer/crops` is read-only (no farmer-side create/delete)
`POST /v1/farmer/crops` → **405 Method Not Allowed** and `DELETE /v1/farmer/crops/{cycle_id}` → **405** (curl-verified on `65.20.92.22:8000`, 2026-12-14); the path supports GET + PATCH only. The app used to POST there and silently swallow the 405 while fabricating a session-only local crop — the user's "add crop" never reached the database or the superadmin panel. **App fixed 2026-12-14:** `addMyCropCycle` now creates cycles via `POST /v1/advisory/crop-plan/confirm` (`{crop, district}` required — the same endpoint the website's Add flow and the app's AI Crop Plan use), which lands in `GET /v1/farmer/crops` and `GET /v1/admin/crop-cycles`; failures throw the server's verbatim message. **Farmer-side delete shipped the same day as a soft delete** (user request): `PATCH /v1/farmer/crops/{cycle_id}` with `status:"deleted"` — verified live that the backend accepts and stores the status but never filters it, so the app filters `deleted`/`removed` in `getMyCropsData`; the superadmin panel keeps the audit row with the deleted status. Hard delete remains admin-only.
**Action (backend team):** either implement `POST/DELETE /v1/farmer/crops` or document the confirm endpoint as the canonical create.

### 17. 🟡 Backend/Ops: market lots + demands datasets wiped between 2026-12-16 and 2026-12-16/17
Live-verified: `GET /v1/admin/lots` total **0**, `GET /v1/market/lots/browse` (all statuses) **0**, `GET /v1/demands/browse` **0** — on 2026-12-15/16 the same endpoints returned 6+ real-user lots and an open demand (`dem_5cfb552fc314`). All lot/demand data disappeared server-side within ~a day.
**User impact:** "my stored data is not shown when I refresh/reopen" reports can be caused by the DB itself losing the data — no frontend can render rows the server no longer returns.
**Action (backend/ops):** confirm whether a redeploy/reset wiped the collections; if lots are meant to expire, document the TTL; audit the wipe path (no user-visible audit trail was found).

### 18. 🟡 Backend: market-lot KYC gate inconsistent with the admin KYC override
`PUT /v1/admin/users/{user_id}/kyc {"status":"VERIFIED"}` succeeds and `GET /v1/users/me` then reports `kycStatus: "VERIFIED"` — yet `POST /v1/market/lots` still returns **403 KYC_REQUIRED** (probe on the demo farmer, 2026-12-16; KYC reverted to PENDING afterward). The JWT carries no kyc claim, so the gate reads the DB but checks a different field than the override sets (likely `kycVerifiedAt` / `signatureVerified`, both left null).
**User impact:** QA/demo accounts can never exercise the gated create flows (lots, equipment, demands, land listings, vehicles); only production KYC flow accounts can.
**Root cause found 2026-12-16:** the gate reads **KYC case documents**, not the admin users.kycStatus override. A verified KYC **case** unlocks it — reproducible demo path (live-proven): `POST /v1/kyc/cases {persona, docs:[{type:"aadhaar", documentId:"any"}]}` → `POST /v1/admin/kyc/{case_doc_id}/verify` → market creates succeed immediately.
**Action (backend team):** still align the admin user-override with the gate (operators expect `PUT .../kyc {status:VERIFIED}` to be enough), and document the gate field.

### 19. 🟡 Backend: uploaded files have no delete endpoint
`POST /v1/uploads` (anonymous or authed) persists files permanently — no `DELETE` exists in the swagger surface (recorded 2026-12-15 when an anonymous probe upload could not be cleaned).
**Action (backend team):** add an upload delete/replace endpoint (or TTL for anonymous uploads); until then QA avoids binary uploads and uses placeholder paths.

### 20. 🟡 Backend: lot moderation `taken_down` is terminal
Live-verified 2026-12-16: after `POST /v1/admin/market/lots/{id}/moderate {action:"takedown"}`, further moderate actions on the lot (approve/takedown) return **409 `LOT_NOT_MODERATABLE` ("cannot approve a lot in status 'taken_down'")** — there is no admin path back. The only possible recovery is the owner-only `POST /v1/market/lots/{id}/relist` (untested — requires the farmer's token).
**App mitigation 2026-12-16:** the My Produce card now maps `taken_down` to a proper chip and exposes a **Relist** action (owner-only `POST /v1/market/lots/{id}/relist`) — the web UI exposes no relist either, so this is an app-extra (widget-tested; live call is owner-token-only). **Action (backend team):** still allow `approve`/`restore` from `taken_down` (or document relist as the required recovery) and surface the moderation state in the superadmin panel.

### 21. 🔴 Backend: admin hard-delete of a produce lot returns 404
Live-verified 2026-12-16: `DELETE /v1/admin/farmers/{user_id}/lots/{lot_id}` **and** the `/api/v1/...` variant both return **404 "Produce lot not found"** for a lot that `GET /v1/admin/lots` lists moments later (probe `lot_d327db7c7768`). QA cleanup is forced to use `moderate {action:takedown}` (row remains) instead of deletion.
**Action (backend team):** fix the lookup inside the admin delete handler (wrong key/collection).

### 22. 🟡 Backend: lot `relist` has no status guard — it publishes anything
Live-verified 2026-12-16: `POST /v1/market/lots/{id}/relist` flips a **`pending_review`** lot straight to **`open`** (no admin). Presumably it also un-rejects `rejected` lots (untested). Relist was presumably meant for `taken_down` only.
**App decision (product, 2026-12-16):** the farmer posting flow deliberately uses this as the **owner-publish** step (create → submit-for-review → relist) because the requirement is "a farmer-posted lot is visible to buyers immediately; admin only monitors/edits/deletes afterwards". The app restricts itself: auto-relist only fires on the lot it just submitted, and the manual **Publish** action renders only on `pending_review` cards — never on `rejected` (moderation decisions must stand).
**Re-verified 2026-12-17 (two behavior updates):** ① `POST /v1/market/lots` now returns the created lot **`open` immediately** — there is no draft stage, so the app skips the chain for open creates and only falls back to submit→relist for non-open creates; ② `submit-for-review` flips even an **`open`** lot back to `pending_review` (it UN-publishes) — the app must never call it on an open lot. Also 2026-12-17: the suspected dev/demo-account hiding in the browse feed was **not** observed (an `open` lot owned by `dev-persona-farmer` was served to other users) — the only browse exclusion is the caller's **own** lots (see #23).
**Action (backend team):** either bless this (document relist as the publish transition) or guard it (only `taken_down` → `open`) and add a first-class owner-publish transition; document the create→`open` behavior and the owner-exclusion in #23.

### 23. 🟡 Backend: `GET /v1/market/lots/browse` hides the caller's own lots
Live-verified 2026-12-17 with farmer vs seller quick-login tokens: an `open` lot owned by `dev-persona-farmer` appears in the seller-token browse feed but is **absent from the farmer-token browse feed**; the karela lot (owner `user_7822841698`) appears in both. So the buyer discovery feed excludes the **authenticated owner's** lots. Correct marketplace semantics, but it makes "I posted as farmer, switched persona, and my lot is nowhere" reports inevitable on one-account-two-persona testing (the app's persona switch keeps one user — `POST /v1/users/me/profiles/{type}/activate` never changes the user id).
**User impact:** the recurring "farmer's produce lot is not showing in vyapari Find Produce" symptom is fully explained by this filter when reporter and lot owner are the same account (2026-12-17 incident: reproduced live, app-fixed).
**App mitigation 2026-12-17:** `browseMarketLots` merges the caller's own `open` lots (from `GET /v1/market/lots`) into the Find Produce feed, flagged `isOwnLot` → **Yours** badge (widget-tested + live-verified).
**Action (backend team):** document the owner-exclusion parameter (e.g. `?includeOwn=1`) or make it explicit in the swagger description ("Open discovery for buyers" currently does not say own lots are excluded).

### 24. 🟡 Backend: swagger spec endpoint broken — `/docs` UI loads but `/openapi.json` 500s
Live-verified 2026-12-17: `GET http://65.20.92.22:8000/docs` returns the Swagger UI page, but its spec URL `GET /openapi.json` consistently returns **500 "Internal Server Error"** (3/3 retries), so no schema/documentation can be pulled programmatically; the UI renders nothing. All 2026-12-17 findings above were instead verified by direct curl probes.
**Resolved 2026-12-18 (backend redeploy, no app change needed):** `GET /openapi.json` now returns 200 and the full spec loads (verified). `/docs` renders accordingly.
**Action (backend team):** none — closed. Kept for history.

### 25. 🟢 Backend: no standalone read endpoint for equipment demand-post quotes (405) — mitigated, document only
Live-verified 2026-12-17: `GET /v1/equipment/demand-posts/{id}/quotes` → **405 Method Not Allowed** for both the post owner (farmer) and quoters (equipment owners). The quote data itself IS reachable — `GET /v1/equipment/demand-posts/mine` embeds the full `quotes` array per post (`{id, ownerId, ownerName, rateRupees, message, availableFrom, availableTo, status, createdAt}`), which is how the app's farmer-side **View quotes (N)** sheet is fed (2026-12-17). Writing quotes (`POST .../quotes`) is owner-role-gated (403 FORBIDDEN_ROLE for farmer tokens — verified).
**Action (backend team):** low priority — either document that quotes are read via `/mine`, or add `GET /v1/equipment/demand-posts/{id}/quotes` for symmetry (and a future owner-side "my sent quotes" list).

### 26. 🟡 Backend: equipment slot waitlist is a write-only black hole
Live-verified 2026-12-17: `POST /v1/equipment/slots/{slotId}/waitlist` exists (404 SLOT_NOT_FOUND for unknown slots), but **no endpoint reads waitlist entries back** — `GET /v1/equipment/waitlist/mine` (farmer) and `GET /v1/equipment/owner/waitlist` (owner) both 404. Any request landing on the waitlist is invisible to both parties forever. Compounding it, a machine id (not a slot id) returns the same 404, so a mis-routed client cannot even tell the write failed.
**User impact (2026-12-17 incident, app-fixed):** the app's old booking sheet fell back to the waitlist with a machine id → every such "request" 404'd server-side while the app showed a local "Waitlisted" row that vanished on refresh — reported as "pending requests not seen and the owner never receives them". App mitigation: the rebuilt Request form always books a real slot (`POST /slots/{slotId}/book` — verified to land in the owner's `GET /owner/requests?status=pending` inbox); the waitlist path is no longer called.
**Action (backend team):** either expose waitlist entries (farmer-side `mine` + owner-side list, ideally surfaced in `/owner/requests` with a `waitlisted` status), or remove/deprecate the waitlist write.

### 27. 🟡 Backend: no delete endpoint for equipment listings
Live-verified 2026-12-17: `DELETE /v1/equipment/{id}` (owner) **and** `DELETE /v1/admin/equipment/{id}` (admin, audit header included) both → **405 Method Not Allowed**; `PUT /v1/equipment/{id}` updates but exposes no status/delist field (422 schema = `name`, `type`, `hourlyRate` required). Once a machine is listed it cannot be removed by anyone — QA probe machines linger on the public board (same class as the lot hard-delete 404, gap #21).
**User impact:** owners cannot delist sold/scrapped machines; QA cannot clean up probe listings (2026-12-17 probe renamed "…(QA — ignore)" and disclosed as the only mitigation).
**Action (backend team):** add owner + admin delete (or a `status: delisted` update field surfaced in `GET /v1/equipment`).

### 28. 🔴 Backend: same-account persona switch makes the account's own produce lots unreachable (browse excludes them AND the owner list is farmer-role-gated)
Live-verified 2026-12-18 (backend redeployed since 2026-12-17 — see notes below). On ONE account wearing both personas (the app's profile switch only changes the server-side `activeProfile` via `POST /v1/users/me/profiles/{type}/activate`; the user id never changes):
1. Farmer posts a lot → `open` (create still returns `open` immediately — verified).
2. Account switches active profile to `seller` (vyapari) → `GET /v1/market/lots/browse` **hides the account's own lot** (gap #23 owner-exclusion, now confirmed to key on the user id, not the active profile).
3. The app's own-lot merge then calls `GET /v1/market/lots` (the only owner-list endpoint) → **403 `FORBIDDEN_ROLE` "insufficient role for this action"** — the endpoint is gated to the farmer active profile (verified: same token succeeds again after re-activating `farmer`).
4. No workaround parameter exists: `browse?includeOwn=true`, `browse?mine=true`, `lots?allProfiles=true` were all probed — no effect / still 403.

**User impact:** the recurring "farmer added a produce lot but it is NOT showing in vyapari Find Produce" report (2026-12-18 incident) — fully reproduced end-to-end. Between two *different* accounts the chain works perfectly (farmer lot → `open` → instantly visible in the other account's Find Produce feed, re-verified 2026-12-18); the hole is only the same-account switch, which is how combined farmer+vyapari users (and QA) actually test.
**App mitigation 2026-12-18 (Layer 2, shipped):** `StorageService` now persists the account's own `open` lots (`agrovercity_own_lots_cache`, cleared on logout) on every successful farmer-profile fetch (`getSellProduceLots` / a successful Find Produce merge). `browseMarketLots` refreshes that cache on a live success and, when the live fetch is refused (403 while seller/vyapari is active), merges the cached lots into the feed with the same **Yours** badge. Verified E2E in the release web build with the real UI flow (My Produce → Profile Switcher → Add Persona → Vyapari → Find Produce): the same-account farmer lot renders from the cache while the live feed of other farmers' lots stays intact (10/10 checks). Limitation: the fallback can be at most as fresh as the last farmer-profile fetch in that browser; a lot withdrawn elsewhere may still render until the next farmer-mode refresh.
**Action (backend team) — the proper fix (Layer 1):** either (a) make `GET /v1/market/lots` return the caller's own lots regardless of active profile (it is "my lots", persona-agnostic by nature), or (b) add `?includeOwn=1` to `GET /v1/market/lots/browse` (gap #23 action). Once either ships, the app cache fallback can be dropped to best-effort.
**2026-12-18 backend redeploy notes (verified by probes):** `POST /v1/auth/quick-login` now requires an explicit `mpin` in the body (`MPIN_REQUIRED` otherwise — the app already sends `mpin: '1234'`, no app change needed); `GET /openapi.json` is fixed (gap #24 closed); new endpoints appeared: `DELETE /v1/market/lots/{id}` (**Withdraw Lot** — replaces the admin-takedown cleanup path for own lots, verified `{"ok":true,"status":"withdrawn"}`) and `DELETE /v1/users/me/profiles/{profile_type}` (**Unlink Profile** — QA account restore now fully possible: activate farmer → withdraw lots → unlink `seller`).

### 29. 🔴 Backend: the whole `/v1/pnl` store is orphaned — crop expenses are unreachable and the summary/report are permanently blank
Live-verified 2026-12-18 (user report: "add expense and season report is not working properly"):
1. `POST /v1/pnl/crops/{crop_id}/expenses` returns `CROP_NOT_FOUND` for **every** id — the farmer's real crop-cycle id from `GET /v1/farmer/crops` (e.g. `dev-persona-farmer_Onion_Rabi`), lowercase/capitalized crop names (`onion`, `Onion`, `ONION`), everything. No user-facing endpoint exists that can register a "PnL crop" (only the admin read/PATCH pair `/v1/admin/farmers/{user_id}/pnl/*`).
2. `GET /v1/pnl/crops` is therefore always empty, `GET /v1/pnl/summary` always `{0,0,0}`, and `GET /v1/pnl/report.pdf` renders a blank "anonymous / unspecified" PDF.
3. The store is also **disconnected from the diary**: after a successful `POST /v1/diary/entries` expense, all `/v1/pnl/*` figures stayed at 0.

**App mitigation 2026-12-18 (shipped):** the P&L page posts farmer crop expenses as **diary expense entries** (`POST /v1/diary/entries` with `type: expense` + `cropName`) — a real, working, per-crop store — reads the summary cards + Crop-wise Economics from `GET /v1/diary/analytics/summary` (`totals` + `byCrop`), and downloads the season report from `GET /v1/diary/report.csv`. Break-even is computed locally (the server's `{totalCost, expectedYieldQuintals} → minSafePricePerQuintal` endpoint works but the app's 5 s timeout made it look dead on slow links). The old hardcoded Soybean/Wheat/Onion crop fallback (whose ids 404 upstream) is gone; the crop picker lists the farmer's actual My Crops.
**Action (backend team):** either accept crop-cycle ids in `/v1/pnl/crops/{crop_id}/expenses` (register PnL crops lazily on first expense) or feed diary expense entries into the PnL store — until then the app stays on the diary pipeline. `ApiService.addPnlCropExpense` / `downloadPnlReport` are retained but unused.

### 30. 🟠 Backend: no expense endpoint for seller / equipmentOwner / landlord / milkVendor / instructor personas (+ no DELETE for home-enterprise lines)
Live-verified 2026-12-18 during the P&L persona-aware rebuild. The only per-user expense stores are: farmer (diary — see #29), transporter (`GET/POST /v1/transport/bookings/{id}/expenses`, route verified live with `BOOKING_NOT_FOUND` for unknown ids), and women hub (`POST /v1/women/home-enterprise/{line_id}/expenses` — verified live end-to-end: line created → expense `amountPaisa` posted → ledger reflects it → expense DELETE works). For **seller (vyapari), equipmentOwner, landlord, milkVendor, instructor** no `POST` expense endpoint exists anywhere in the openapi spec.
**App state (shipped):** those personas get a clear "Expense entry is not available for this persona yet" state on the P&L Add Expense button instead of a broken farmer form.
**Action (backend team):** add persona-appropriate expense endpoints (vyapari: procurement/shop expenses; equipmentOwner: maintenance/fuel per machine; landlord: plot upkeep per plot — `/v1/land/plots/{plot_id}/expenses` already exists and could be surfaced; milkVendor: collection-day expenses; instructor: academy expenses). Also: `DELETE /v1/women/home-enterprise/{line_id}` is missing (only expenses are deletable) — QA test lines cannot be cleaned up by any user/admin API.

### 31. 🟠 Backend: the gamification rewards catalog is server-seeded static data with no delete/update API (user: "remove all static data from the database")
Live-verified 2026-12-19. `GET /v1/gamification/rewards` returns a fixed seeded list (खाद वाउचर voucher · मिट्टी जांच soil_test · विशेषज्ञ कॉल expert_call · कार्यशाला छूट workshop · …) and **every row is `available: false`** — none are actually redeemable, and rows have no id (keyed by `type`). The only admin write is `POST /v1/admin/gamification/rewards` (add more); **no endpoint exists to list, update or delete the seeded rows**, so they cannot be removed from the database by any user/admin API.
**App state (shipped, user decision 2026-12-19 "a"):** the Rewards Store renders only rows with `available == true`, so the fake catalog stays hidden until real, available rewards are added; the restock message shows otherwise.
**Action (backend team):** either delete the seed rows (DB-level) or expose list/PATCH/DELETE on `/v1/admin/gamification/rewards`.

### 32. 🟠 Backend: `POST /v1/admin/gamification/adjust` succeeds but does NOT change the user-facing balance
Live-verified 2026-12-19 while reversing 100 test coins minted by a referral-invite probe on `dev-persona-farmer`: the endpoint returned `{"success":true}` and wrote an `amount:-100, source:"admin"` row visible in `GET /v1/admin/gamification/ledger`, but `GET /v1/gamification/status` still reports the pre-adjustment `agriCoins` and the user-facing `GET /v1/gamification/ledger` never shows the adjustment. Admin coin corrections are effectively write-only for QA cleanup.
**Action (backend team):** make admin adjustments flow into the same balance the user-facing status/ledger read (or document the intended store + a working reversal path).

### 33. 🟡 Backend: referral invites have no delete/cancel API and mint reward coins at INVITE time
Live-verified 2026-12-19. `POST /v1/referrals/invite` (valid `{name, phone}` E.164) immediately **credits the inviter 100 AgriCoins** and creates a permanent `referred[]` row (`status: invited`) — even though the in-app copy says 50 coins on verified joining. No endpoint can delete/cancel an invite record (`GET /v1/admin/referrals/attributions` only covers joined users), so QA invite probes (e.g. `dev-persona-farmer` → "Live Test Farmer" `+919999900001`) are irreversible.
**Action (backend team):** (a) reconcile the reward amount/timing with the documented 50-on-verified-joining rule (mint on join, not on invite), and (b) add a cancel/delete for `status: invited` rows.

### 34. 🟡 Backend: vault document upload accepts only file+docType — no per-document metadata (village/district/owner)
Live-verified 2026-12-19 during the My Land Records upload build-out. `POST /v1/vault/documents` (multipart) accepts ONLY `file` + `docType` (aadhaar | 712 | bankPassbook | soilHealthCard | other); `VaultDocumentOut` returns id/docType/fileName/downloadUrl/uploadedAt/sizeBytes — **no village/district/taluka/owner/place fields anywhere**. The admin console schema `VaultDocUploadIn` (title/doc_type/category/notes) exists but only on the ADMIN route.
**App mitigation 2026-12-19 (shipped):** the record's location is embedded in the uploaded **file name** (`712_<gat>_<village>_<taluka>_<district>.ext` — visible in the admin panel and reparsable on re-pick) plus a per-user local metadata sidecar in `StorageService` (`agrovercity_land_record_meta`, cleared on logout). Vault download URLs (`/local-uploads/…`) are public, which also suits the "download any time" requirement.
**Action (backend team):** accept and return document metadata (title/place/village/taluka/district) on the user vault route so records are self-describing server-side.

### 35. 🟠 Backend: hard 5 MB upload cap on both upload routes (`POST /v1/uploads` 400, `POST /v1/vault/documents` 413)
Live-verified 2026-12-19. Both routes reject anything over 5 MB — `/v1/uploads`: `400 VALIDATION_ERROR "file exceeds 5 MB" (fieldErrors.files)`; vault: `413 FILE_TOO_LARGE "फ़ाइल 5 MB से बड़ी नहीं हो सकती"`. There is no chunked/resumable upload, so the cap cannot be raised from a client.
**App mitigation 2026-12-19 (shipped):** `lib/utils/upload_guard.dart` — every upload is pre-checked against a 4.75 MB working cap; oversized photos are re-encoded smaller with pure-Flutter codecs (filename switches to `.png` to match the magic bytes), oversized PDFs are rejected up front with a trilingual "choose a file under 5 MB" message instead of a raw server error.
**Action (backend team):** raise the cap (land-record PDFs scanned at high quality routinely exceed 5 MB) or add chunked upload.

### 36. 🟡 Backend: disease-scan APIs return non-obvious field names; persistence works fine
Live-verified 2026-12-19 (POST → stored → listed → DELETE, all clean). `POST /v1/advisory/disease-scan` and `GET /v1/advisory/disease-scans` use **`diseaseName` / `chemicalTreatment` / `organicTreatment` / `dosage` / `severity` / `preventiveCare`** (not `disease`/`treatment`/`organic`), and rows wrap the result in a `diagnosis` object with top-level `confidence`/`createdAt`/`photoUrl`. The mobile app read legacy keys, so result cards rendered "Unidentified pathogen" and history rows looked un-stored (fixed 2026-12-19 — old keys kept as fallbacks). No backend change required; documented so the web client and future apps read the right keys.

### 37. 🟡 Backend: referral model knows only `invited` / `joined` — no verification milestone
Live-verified 2026-12-19. `GET /v1/referrals/summary` → `ReferredUser{name, phone, status: invited|joined, invitedAt, joinedAt, rewardCoins}`; stats `{invited, joined, totalEarnedCoins}`. The old app copy about "Awaiting 7/12 verification" / "Coins Credited on verification" described states that do not exist (removed 2026-12-19 per user decision — chips now read Joined / Awaiting joining). Related pre-existing gaps: invites mint reward coins at invite time and are immutable (#33), and admin coin adjustments don't move the user-facing balance (#32).

### 38. 🟠 Backend: home-enterprise graph ignores from/to and the export endpoint is CSV-only (no PDF)
Live-verified 2026-12-19. `GET /v1/women/home-enterprise/graph` returns a fixed 6-month series and **silently ignores `from`/`to` query params** (identical response probed with and without) — the app's graph date filter (user request) slices the loaded buckets client-side. `GET /v1/women/home-enterprise/export` returns **CSV text** (`product,quantity,month,revenue_paisa,…`) and **no PDF export endpoint exists** anywhere in the spec — the app's Export Ledger (PDF) generates the document in-app (`lib/utils/ledger_pdf.dart`, pure-Dart base-14 Helvetica writer; validated with poppler `pdfinfo`/`pdftotext`, zero syntax errors, multi-page). The old CSV client (`exportEnterpriseLedger`) was removed from `ApiService` as unused.
**Action (backend team):** honour `from`/`to` on the graph endpoint (or add a range param) and offer `format=pdf` on the export route.

### 39. 🟡 Backend: no panchang/calendar data beyond today's Śaka date
Live-verified 2026-12-19. The only Indian-calendar data in the whole API is `GET /v1/women/dashboard` → `calendar: {sakaYear, month, day, label}` (e.g. "Margashirsha 28, 1948 Śaka"). No endpoint serves tithi / nakshatra / festivals / month lists. The app's dashboard calendar (2026-12-19: tappable → `IndianCalendarPage` with today's full details + the full Śaka year) derives the rest client-side (`lib/utils/saka_calendar.dart`): official national-calendar month lengths (Vaisakha–Bhadrapada 31, Ashwin–Phalguna 30, Chaitra 30/31 leap), leap = Gregorian rule on `sakaYear + 78`, anchored to the server's today — verified to reproduce the real 1948 Śaka layout (Chaitra 1 = 2026-03-22, Margashirsha 1 = 2026-11-22). Only the current month is server-anchored; neighbouring civil months can drift ±1 day vs the lunisolar panchang, and festival data is not invented.
**Action (backend team):** if tithi/festival detail is wanted, expose a panchang feed (source: ICAL / ephemeris service).

### 40. 🟠 Backend: milk-vendor client creation requires an existing product (INVALID_PRODUCT) — and all milk-vendor endpoints are KYC-gated
Live-verified 2026-12-19 while root-causing the user report "add client is not working" (milk vendor persona). Two stacked behaviours:
1. **KYC gate** — every `/v1/milk-vendor/*` route returns `403 KYC_REQUIRED "vendor KYC must be verified before using milk vendor features"` until the account's KYC is VERIFIED (admin override `PUT /v1/admin/users/{user_id}/kyc` works; note the override enum only accepts lowercase `'pending'` for restore — uppercase `PENDING` fails validation).
2. **Product prerequisite** — with KYC passed, `POST /v1/milk-vendor/clients` with the app's website-parity payload fails `422 INVALID_PRODUCT "defaultProductId must be one of your products (fieldErrors.defaultProductId: required)"`. A `milkType` fallback is NOT accepted. A vendor with zero products (fresh accounts — `GET /products → {data: []}`) therefore **cannot add their first client until they create a product first**, and vendor-side product DELETE does not exist in the spec (created products are immortal — no QA cleanup possible).
**App mitigation 2026-12-19 (shipped):** the Add Client sheet detects the no-products state and creates the first product inline before the client (`POST /products {name, ratePerLiterRupees}` → new `ApiService.createMilkProduct` → `defaultProductId` on the client); WhatsApp numbers are E.164-normalized. Covered at widget level (live product creation avoided — no delete API).
**Action (backend team):** either accept `milkType` when the vendor has no products, or auto-create a default product on first client; add a product delete for QA/data-hygiene.

### 41. 🟡 Backend: milk client has no explicit deactivation or edit timestamps — history derives them
Live-verified 2026-12-19 (admin client list — a real client's row). The client object stores `createdAt`, `updatedAt`, `status` (active/paused/deactivated) and **`pauseRanges: [{startDate, endDate, reason}]`** — pause/resume history is fully server-side (reason included), which is what the app's Client History timeline uses. There is **no dedicated deactivation timestamp and no edit log**: the app labels the deactivation date as approximate (derived from `updatedAt`), and profile edits are not individually recorded.
**Action (backend team):** record status-change events (deactivate/reactivate with timestamps) and optionally profile-edit events on the client object.

### 42. 🔴 Backend: the milk delivery/bill write contracts differ from the swagger's implied shape — `liters`/`month`/`reason` are all silently wrong
Live-verified 2026-12-19 with a fully-deletable admin-created fixture (client + deliveries + a generated bill, all cleaned; KYC toggled and restored). The swagger declares free-form bodies (`additionalProperties: true`) but the server enforces:
- **`POST /v1/milk-vendor/deliveries`** requires `quantityMilliLitres` (> 0 → INVALID_QUANTITY "delivered quantity must be positive"; `liters` is IGNORED), `productId` (INVALID_PRODUCT "product must be one of your products"), and a rate — a product rate rule (Milk & Rates) or explicit `ratePaisaPerUnit` (RATE_REQUIRED). **`status` must be `delivered`/`skipped`/`paused`** (INVALID_STATUS otherwise) — the website's "Missed"/"Holiday" choices map to `skipped`; `notes` IS stored on the entry. `status: 'skipped'` with quantity 0 is accepted and surfaces in `GET /today` as `skippedCount`. Duplicate client+date+shift → 409 DUPLICATE_DELIVERY ("edit it instead").
- **`POST /deliveries/bulk`** — same per-entry contract; shape `{entries: [{clientId, productId, quantityMilliLitres, ratePaisaPerUnit, status?}], date, shift}` verified 200.
- **`PATCH /deliveries/{id}`** (corrections) requires `correctionReason` (REASON_REQUIRED — `reason` is rejected) and re-validates `ratePaisaPerUnit`; the app sends `{quantityMilliLitres, ratePaisaPerUnit, correctionReason}`.
- **`POST /bills` + `/bills/preview`** require `periodStart`/`periodEnd` (YYYY-MM-DD → INVALID_PERIOD; `month` alone rejected). With a recorded delivered delivery, preview returns lineItems + deliveryIds and generate 201s (bill MV-0001 created in the probe).
- The website's `addClient` field names (`defaultQuantityLiters`, `ratePerLiter`, docs' ClientCreateIn) differ from what the app sends — both pass schema (free-form), but the app's keys are what the live business layer validates.
- `GET /today` rows carry `entryId`, `status`, `quantityMilliLitres`, `amountPaisa`, `productId`, `productName`, `resolvedRatePaisaPerUnit`, `required`, `paused` — the app's Today tab now sources product/rate/saved/skipped state from these rows.
**App fixed 2026-12-19 (shipped):** Today-tab save/update/skip/bulk payloads, Punch Sheet correction + bulk-mark-day payloads, and bill preview/generate period fields (`ApiService.milkBillPeriod`).
**Cleanup residue (no delete APIs exist):** one product "QA Contract Product" and one **cancelled** bill "MV-0001" remain on the dev-persona account; KYC restored to PENDING; clients/deliveries 0.
**Action (backend team):** publish real request schemas in the swagger (stop relying on free-form bodies), and add vendor-side delete for products/bills (QA + data hygiene).

### 43. 🔴 Backend: `POST /v1/milk-vendor/rates` crashes with a 500 on the documented-ish shape
Live-verified 2026-12-19 (probe created one rate rule — deleted via `DELETE /v1/admin/milk-vendor/rates/{id}`, 0 left; product reactivated; KYC restored). The app's website-parity payload `{productName, ratePerLiterRupees, effectiveFrom}` → **500 Internal Server Error** (the server looks the product up by name and crashes instead of 422-ing). The accepted contract is `{productId, ratePaisaPerUnit (positive integer paisa/litre), effectiveFrom (YYYY-MM-DD), clientId?}` → 201; `clientId` omitted/null = the website's "— Vendor default —". `ratePerLiterRupees` → 422 INVALID_RATE. Products deactivate/reactivate via `PATCH /products/{id} {active: bool}` (200, `active` flag on the product — app now renders greyed + chip + toggle).
**App fixed 2026-12-19 (shipped):** the Add-rate form rebuilt to the website's full shape (Product* dropdown of the vendor's own products, Client "— Vendor default —" dropdown, Rate ₹/L*, Effective from* date picker) posting the verified contract; product cards gained deactivate (confirm) / reactivate.
**Action (backend team):** return 422 (not 500) for unknown product names on the rates route, and publish the real schema.
- **`POST /v1/milk-vendor/payments`** requires `amountPaisa` (positive integer — `amountRupees` → 422 INVALID_AMOUNT, so the app's old payment form never worked live); accepted + stored shape `{amountPaisa, paymentDate, method ('cash'|'upi'|'bank'), externalReference, notes}` → 201. Bill generate accepts `adjustmentsPaisa` (stored on the bill and nets against the total, live-verified — balance math confirmed) but the `notes` field is NOT persisted on the bill (stored `notes: null`) — kept in the form per the website, backend action: persist it.


## F. Tier-2 Persona Removal Spec (backend team — 2026-12-16 decision)

**Decision (user):** permanently remove the backend-only personas below. The 9 finalized v1 personas (farmer, landlord, transporter, seller, equipmentOwner, milkSeller, womenHub, agriMarketSeller, instructor) are **not to be touched**. `superadmin` stays an admin-login path (phone + MPIN), not a quick-login persona.

### F.1 Remove these 11 persona keys + their dev accounts
Live-verified via `POST /v1/auth/quick-login` (each currently mints a `dev-persona-<key>` JWT):

| Key | Dev account | API family |
|---|---|---|
| `broker` | dev-persona-broker | `/v1/broker/*` — **KEEP THE API** (see F.2) |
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

**Where to remove:** the quick-login persona allowlist, the persona/role normalizer, any registration persona list, and the dev-account seed data. Website repo: drop the same keys from `src/lib/personas.ts` `PERSONA_ALIASES` (broker, dairyManager, vet, fpoManager, exporter, directBuyer, bankManager, insuranceProvider, coldStorageProvider, gaushalaManager, nursery + their alias spellings).

### F.2 DO NOT DELETE — Tier-1 load-bearing
- **All 9 Tier-1 API families** (`/v1/farmer`, `/v1/advisory`, `/v1/market`, `/v1/land`, `/v1/transport`, `/v1/demands`, `/v1/offers`, `/v1/equipment`, `/v1/milk-seller`, `/v1/women`, `/v1/marketplace`, `/v1/courses`, `/v1/teachers`).
- **`/v1/broker/*` (23 paths)** — it is the **live API family of the Tier-1 Agri Vyapari module** (dashboard, trust-tier, commissions, settlements, leads, deals, chat-room). Verified in this app at `lib/services/api_service.dart:6231-6384`. The backend role/profile-type name `broker` for vyapari users also stays: the admin gateway maps `agriVyapari → "broker"` (`superadmin_gateway/backend/app/routers/users.py:25` and siblings). Only the standalone `broker` login persona is removed.
- Note (pre-existing, observed during this analysis): `/v1/broker/*` is role-gated to the `broker` role while `seller` quick-login tokens get 403 FORBIDDEN_ROLE — the app degrades those reads to empty by design (documented in docs/07). Untangling that is a separate backend question, out of scope here.

### F.3 Phase 2 — retire the 10 unused API families (only after website check)
The app references **none** of these (grep-verified 2026-12-16). Before deleting any family, the website repo must be checked per family — these paths look like user-facing services the web may still expose (dairy console, exporter RFQs, vet booking, FPO directory, insurance purchase, cold-storage booking, gaushala, nursery, bank accounts): `dairy-manager`, `dairy`, `vets`, `livestock/vet`, `fpo`, `exporter`, `bank-accounts`, `insurance`, `post-harvest`, `gaushalas`, `livestock/gaushala`, `nursery`. Delete only families confirmed unused by both frontends; the app needs no changes either way.

### F.4 Local repos — verified, no changes needed
- **Mobile app:** ships none of the 11 personas; keeps the defensive `broker → seller` alias for legacy profile data (unchanged).
- **superadmin gateway:** every `broker` string is the vyapari profile-type mapping (Tier-1) — do not "clean" them; no Tier-2 persona surfaces exist here. Deployment note: the deployed gateway still has the unpushed drift flagged as BUG-06.
