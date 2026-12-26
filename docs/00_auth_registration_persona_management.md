# 00. Auth, Registration & Persona Management (foundation)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

Feature scope source: `mainfeatures.md` (finalized personas & frontend features)

> **Parity policy (docs/11 §Scope & Parity Policy):** every web account/access flow (`mainfeatures.md` §2.1) and public surface (§2.4) is in app scope; the persona roster must match the **9 canonical IDs** (§1) exactly — app-side key mismatches and the missing `agriMarketSeller` are tracked in `gapmodule0.md`.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

**Auth note:** all endpoints need `Authorization: Bearer <token>` from `POST /v1/auth/login` (persona + MPIN) or OTP flow. Persona activation: `POST /v1/users/me/profiles/{profile_type}/activate` with `profile_type` ∈ `farmer`, `seller`, `transporter`, `womenShg`, `equipmentOwner`, `instructor`, `landlord`, `milkVendor`, `vyapari`.

**Persona display labels (mandatory — website `PERSONA_LABELS` verbatim, full table in `docs/13_web_canonical_labels.md` §1):** Farmer / Kisan · Farm Landlord · Transporter / Gadi · Agri Vyapari · Equipment Owner · Woman Hub · Agri Market Seller · Milk Vendor / Doodh Vala · Gurukul Instructor (finalized 9, `mainfeatures.md` §1). The persona switcher, registration wizard and profile screens must render these exact strings. **Exception (user decision, 2026-12-10):** the app roster ships a single vyapari persona titled **"Vyapari"** (key `seller`) — the duplicate `vyapari`-keyed "Agri Vyapari" entry (server-dropped alias) was removed; the server still echoes `broker` for these accounts, which `ApiService.appPersonaKey` maps back to `seller`.

---

- [x] Phone check / login / MPIN — `POST /v1/auth/check`, `POST /v1/auth/login`, `POST /v1/auth/mpin/verify` — ✅ **done successfully** (verified live 2026-11-28: check/login return tokens; `mpin/verify` → `{"ok":true}`; wired in `lib/services/api_service.dart` → `checkPhone`, `loginWithPhoneMpin`, `verifyMpin`)
- [x] OTP — **Firebase Phone Auth** (production) — `POST /v1/auth/firebase-verify` — ✅ **done successfully 2026-12-26** (real SMS via Firebase Authentication (Phone provider, project `agrovercity-bafec`) → `FirebaseOtpService.confirmOtp` → Firebase ID token → `firebase-verify` returns the same onboarding/full token pair as before and is persisted via `StorageService.saveAuthData`; implemented per `otp-android.md`. The old backend demo OTP (`POST /v1/auth/otp/send` + test-mode `devOtp` auto-fill → `POST /v1/auth/otp/verify`) is kept behind the rollback flag `kUseFirebaseOtp` in `lib/services/firebase_otp_service.dart`)
- [x] Registration wizard — `POST /v1/auth/register`, `POST /v1/auth/registration/profile`, `POST /v1/auth/registration/complete` — ✅ **done successfully** (verified live: `registration/profile` with `mpin` → `registrationStatus: pendingKyc`; `registration/complete` with the KYC session id → HTTP 200 + full token pair, MPIN login works afterwards. Wizard wires profile submit at the MPIN step and complete after KYC. **2026-12-07 fix:** Path A `/v1/auth/onboard` is *"genuinely NEW phone number only"* per swagger — existing numbers (completed **or** mid-registration) get `409 ACCOUNT_EXISTS`, which broke every first-time registration because step 1's OTP verify already did find-or-create on the number. The wizard now completes via the OTP-verified flow and calls onboard only as the no-onboarding-token fallback; a 409 there maps to *"This number is already registered — please log in with your MPIN."* + Login tab; OTP verify with `isNewUser=false` routes to Login **only** when `registrationStatus == 'completed'` — mid-registration numbers (`pendingProfile`/`pendingKyc`) resume the wizard (their MPIN may not exist yet — login would fail `MPIN_NOT_SET`). Note: `/v1/auth/register` is implemented in `ApiService.registerWithFirebase` but the server requires a genuine Firebase `idToken` — the app uses the OTP path instead)
- [x] Token refresh / logout — `POST /v1/auth/refresh`, `POST /v1/auth/logout` — ✅ **done successfully** (verified live: refresh rotates the token pair and is persisted by `ApiService.refreshAccessToken`; logout → `{"ok":true}` and is called from the profile screen log-out button via `ApiService.logout`) — **2026-12-26 hardening:** `ensureAuth({allowOnboarding})` inspects the stored JWT's `type` claim; a pendingKyc account's restricted ONBOARDING token is rejected UP FRONT for module calls with a coded, actionable `ONBOARDING_TOKEN` exception ("Complete your identity verification (KYC)…") instead of the server's cryptic `401 INVALID_TOKEN` (live-reproduced on equipment browse/request + produce post); the registration/KYC family opts in via `allowOnboarding: true`. Tests: `test/onboarding_token_guard_test.dart`
- [x] Profile list / switch / activate — `GET /v1/users/me/profiles`, `POST /v1/users/me/profiles/{profile_type}/activate` — ✅ **done successfully** (verified live. Server activation expects server profile types — app keys are mapped via `ApiService.serverProfileType` (`milkVendor`→`milkSeller`) and responses are normalized back via `ApiService.appPersonaKey` (`broker`→`seller` for the single Vyapari persona, `milkSeller`→`milkVendor`, …) + `PersonaOption.findByKey`)
- [x] Link new profile — `POST /v1/users/me/profiles` (body: `profileType`) — ✅ **done successfully** (verified live: linking works; already-linked returns `PROFILE_ALREADY_LINKED` treated as success; server rejects app aliases with `INVALID_PROFILE_TYPE`, hence the mapping above. Profile Switcher sheet shows a "Link" badge on unlinked personas and links-then-activates on tap)
- [x] Persona setup during onboarding — `PUT /v1/users/me/persona-setup` — ✅ **done successfully** (verified live: persists village/tehsil/district/landAreaAcres/soilType/irrigationType; called from the registration wizard completion step via `ApiService.personaSetup`)
- [x] Per-persona dashboard payload — `GET /v1/users/me/dashboard/{profile_type}` — ✅ **done successfully** (verified live for `farmer`, `transporter`, `seller`, `instructor`, `broker`, `dairyManager`, `womenHub`, `farmLandlord`; returns `metricPills` / `quickActions` / `liveActivity`, rendered as metric pills on `PersonaLandingScreen` via `ApiService.getPersonaDashboard`)
- [x] KYC — `GET /v1/kyc/me`, `GET /v1/kyc/status`, `POST /v1/kyc/sessions`, `POST /v1/kyc/sessions/{session_id}/aadhaar-otp`, `POST /v1/kyc/sessions/{session_id}/aadhaar-verify`, `POST /v1/kyc/cases/{case_id}/docs/{doc_id}/upload` — ✅ **done successfully** (verified live end-to-end: session create (`method` must be `aadhaar_okyc` or `digilocker`) → Aadhaar OTP (test mode returns `devOtp`, auto-filled in the UI) → verify → `status: verified` with `verifiedName` + `maskedAadhaar`. KYC card (`lib/widgets/kyc_verification_card.dart`) runs this live flow with an offline demo fallback; after verification it files a KYC case (`POST /v1/kyc/cases`, added as a supporting call) and uploads the UIDAI verification receipt into the `aadhaar` doc slot — the upload endpoint requires a real `caseId`/`docId` and a supported file content type (`application/pdf`/image; `text/plain` is rejected)

---

## Implementation Notes (2026-11-28)

**Files changed**
- `lib/services/api_service.dart` — added `verifyMpin`, `registerWithFirebase`, `submitRegistrationProfile`, `completeRegistration`, `refreshAccessToken`, `logout`, `linkProfile`, `personaSetup`, `getPersonaDashboard`, `createKycSession`, `sendKycAadhaarOtp`, `verifyKycAadhaarOtp`, `getKycMe`, `getKycStatus`, `createKycCase`, `uploadKycDocument`, plus `serverProfileType` / `appPersonaKey` persona-key mapping; `switchPersona` activates via server profile types; `submitRegistrationProfile` / `personaSetup` map persona arrays to server types.
- `lib/services/storage_service.dart` — added `getRefreshToken`, `saveTokens`, `getLoginTime`, `getLastLogoutTime` (login time saved on every auth; last logout recorded in `clearAll`).
- `lib/models/kyc_model.dart` — added `KycSession` (with `authorizationUrl`), `KycAadhaarOtpResult`, `KycCase`, `KycCaseDoc`; later removed the `AppFeatureConfig.enableKyc` flag (KYC is a fixed wizard step).
- `lib/models/persona_option.dart` — `findByKey` normalizes server profile types (`broker`, `dairyManager`, `farmLandlord`, `womenHub`) to app persona keys.
- `lib/widgets/kyc_verification_card.dart` — **"Login with DigiLocker"** flow: creates a `digilocker` KYC session, opens `authorizationUrl` with `url_launcher`, polls `POST .../refresh` until verified (cancel + 3-min timeout); test-mode Approve/Deny helper (`POST .../provider-callback`); post-verification KYC case + receipt upload kept. The manual Aadhaar-number + OTP UI was removed (the `aadhaar_okyc` service methods remain in `ApiService` — server supports both).
- `lib/widgets/aadhaar_number_formatter.dart` — **removed** (orphaned after the Aadhaar-number UI was dropped).
- `lib/screens/registration_wizard_screen.dart` — MPIN step submits `registration/profile` and hosts the **multi-persona chip selector** (farmer primary); completion calls `personaSetup` (with selected personas) and `registration/complete` (Path A onboard kept as fallback); KYC is now a **fixed step** (the `enableKyc` param, `_enableKyc` state and the ENABLE_KYC toggle pill were removed).
- `lib/screens/home_screen.dart` — **KYC nudge modal** after login (once per session; checks `GET /v1/kyc/me`, skips when verified; routes to the standalone KYC screen).
- `lib/screens/kyc_verification_screen.dart` — **KYC status card** (standalone mode) showing `kycStatus`, verified name, masked Aadhaar, case count, test-mode badge.
- `lib/screens/user_profile_screen.dart` — log-out calls `POST /v1/auth/logout`; added **Session Info** row (login time / last logout sheet).
- `lib/widgets/profile_switcher_sheet.dart` — fetches linked profiles, "Link" badge + link-then-activate for unlinked personas.
- `lib/screens/persona_landing_screen.dart` — live per-persona dashboard metric pills / quick-action count.
- `pubspec.yaml` — `http_parser` made an explicit dependency (was transitive via `http`) for multipart `MediaType`; `url_launcher` added to open the DigiLocker consent page in the system browser.

**Server quirks discovered (live probing)**
- Link/activate/dashboard profile types are server-side names: `broker` (= the single Vyapari persona, app key `seller` since 2026-12-10), `dairyManager`/`milkSeller` (= milkVendor), `farmLandlord`, `womenHub`; app aliases are rejected (`INVALID_PROFILE_TYPE` / `PROFILE_NOT_LINKED`).
- `/v1/auth/registration/complete` only accepts the onboarding token and a `pendingKyc` registration state; on success it returns the final token pair and revokes the onboarding token. The success path can be slow (>15 s) — the app time-boxes it to 12 s and treats timeout as non-fatal.
- `/v1/kyc/cases` requires a full (non-onboarding) token; during fresh registration the receipt upload silently skips and can be re-run later from an authenticated session.
- KYC session `method` must be `aadhaar_okyc` or `digilocker`.
- Test mode: the backend demo OTP endpoints return `devOtp` in the response (only reachable with `kUseFirebaseOtp = false`); `GET /v1/kyc/me` reports `testMode: true`, `provider: mock`. For the Firebase transport, E2E uses Firebase console test phone numbers (e.g. `+919876543210` / `123456`) — the OTP field is never auto-filled in production.

**Verification** — `flutter analyze`: no issues. `flutter build web --release`: ✓ built. Live API sweep (fresh phone → OTP → registration/profile → KYC verify → registration/complete → MPIN login → KYC case + upload → persona link/activate/dashboard/refresh/logout): all passing. Pre-existing note: `test/widget_test.dart` ("App renders login screen") was already failing before this change — the app boots into `SplashScreen`, so the login-screen expectation is outdated.

---

## Firebase Phone OTP (2026-12-26, `otp-android.md`)

The backend-generated demo OTP (server `devOtp` auto-filled into the OTP
field) is replaced with **real SMS OTP via Firebase Authentication (Phone
provider)** — the same architecture as the website:

1. User enters the phone → `FirebaseOtpService.sendOtp('+91…')` sends a real SMS (Android auto-retrieval / instant verification supported via the `onAutoVerified` callback — the wizard exchanges the token and skips the OTP screen).
2. User enters the code → `FirebaseOtpService.confirmOtp` → Firebase ID token.
3. `ApiService.firebaseVerify(idToken)` → `POST /v1/auth/firebase-verify` → app token pair (restricted **onboarding** pair for new/pending users, full pair for completed users).

**Files**
- `lib/services/firebase_otp_service.dart` — **new**: send / confirm / auto-retrieval / resend-token / `freshIdToken` / `signOut`, friendly `firebaseOtpErrorMessage` mapping, and the rollback flag `kUseFirebaseOtp` (`false` → old demo path instantly).
- `lib/services/api_service.dart` — added `firebaseVerify`; `logout` also signs out of Firebase.
- `lib/screens/registration_wizard_screen.dart` — `_handleSendOtp` / `_handleVerifyOtp` use the Firebase transport (demo path kept behind the flag); the post-verify downstream (`completed` → route to Login, MPIN step, registration/complete) is shared unchanged in `_proceedAfterOtp`; Android auto-verification wired via `_handleAutoVerified`.
- `lib/widgets/forgot_mpin_sheet.dart` — same transport swap; **fixes a live bug**: the sheet previously sent the app `accessToken` to `/v1/auth/mpin/reset`, which expects a Firebase ID token (`401 INVALID_FIREBASE_TOKEN`) — it now stores the verified Firebase ID token from `confirmOtp`.
- `lib/main.dart` — `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` before `runApp`.
- `lib/firebase_options.dart` — **new** (hand-written; Android reuses the website's web config values, project `agrovercity-bafec`).
- `pubspec.yaml` — `firebase_core ^5.3.0`, `firebase_auth ^7.2.0`.
- `android/settings.gradle.kts` / `android/app/build.gradle.kts` — `com.google.gms.google-services` plugin (declared in settings, applied in app), `minSdk = 23`; `android/app/google-services.json` added.

**Backend prerequisites (Step 0 of `otp-android.md`, applied to `AGROVERCITY-05_10_2026/backend/app/routers/auth.py` 2026-12-26 — deploy to `65.20.92.22:8000` before shipping):**
- **Patch A** — `firebase_verify` now marks brand-new users `registrationStatus: pendingProfile` / `kycStatus: unverified` / `registrationMobileVerifiedAt` (mirrors `otp_verify`), so new registrations get the restricted onboarding token and `/v1/auth/registration/complete` no longer hard-fails with `403 REGISTRATION_MOBILE_UNVERIFIED`.
- **Patch B** — `_find_or_migrate_firebase_user` looks up by Firebase uid, falls back to a legacy phone-derived (`user_…`) account and migrates it (one phone never has two accounts; forgot-MPIN recovery keeps persona/farm data). Used by `firebase_verify`, `register` and `mpin_reset`.

**Pending console work (Step 1, needs Firebase console access):** register the Android app (`com.agrovercity.agrovercity_mobile`) in project `agrovercity-bafec` with the debug SHA-1 `E1:BD:A0:49:2F:CA:9F:20:B6:D1:57:36:56:61:3F:3C:FD:D3:A1:16` (SHA-256 `C3:1A:73:EF:88:FF:56:F8:96:5A:0F:FE:51:53:56:B3:3A:1E:BC:FC:0B:5E:17:1D:E4:72:C2:AB:3C:25:23:C3`), enable the Phone provider (Blaze plan), add test phone numbers, and download the real `google-services.json` (the committed file carries a placeholder `mobilesdk_app_id` so the build passes; the release build is debug-signed, so the debug SHA-1 covers it — repeat when a real upload keystore arrives).

**Verification** — `flutter analyze`: no issues; `flutter test` (incl. `registration_onboard_conflict_test.dart`, which forces `kUseFirebaseOtp = false` since Firebase plugins can't run under `flutter_test`): all passing; `flutter build apk --release`: ✓.

---

## App Design & Theme

Reference images: `images_reference/login/6273769698797229206.jpg`, `images_reference/registration/1.jpg`–`5.jpg`, `images_reference/logo_cropped.png`, `images_reference/logo_splashscreen.mp4`. Shared tokens: `docs/12_app_design_theme.md`.

- **Splash:** animated `logo_splashscreen.mp4` — logo badge emergence, floating green leaf particles, tagline fade-in (`LEARN • GROW • FEED THE WORLD`), tap-to-skip, then fade transition to Login (unauthenticated) or Home (active session).
- **Brand header:** logo badge + `AGROVERCITY` wordmark with `कृषी डिजिटल सेतू` tagline; language pill (`🌐 मराठी ▾` / `english` / `MR`) pinned top-right.
- **Auth card:** white rounded card with segmented pill tabs — active `Login` tab in soft mint `#EAF7EE` with green outline, inactive `Registration` in grey.
- **Inputs:** rounded outlined fields with leading icon in pastel-green circle; WhatsApp number field with `+91` prefix and dashed placeholder; 4-digit MPIN field with eye visibility toggle; OTP field with countdown + resend.
- **CTAs:** full-width emerald gradient pill buttons with arrow — `→ Secure Login`, `Send OTP →`, `MPIN सेव्ह करा आणि पुढे जा →`. Text links in green (`MPIN Forget? →`, `सीधा लॉगिन करें →`).
- **Registration wizard:** step indicator chips (`1. मोबाईल व … ✓ → 2. MPIN सुरक्षा → 3. खेत व फसल`), modular e-KYC step in the same white-card style with UIDAI consent.
- **Persona activation:** profile tiles follow the profile-switcher pattern (`images_reference/profile_switch/profile_switch.png`) — pastel icon square + name + radio.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §2.1, §2.4)

Only the account/access features active on the web frontend are in scope:

| Web option | Web route | Mobile equivalent | Status |
| :--- | :--- | :--- | :--- |
| Mobile registration & login with **OTP** | `/register`, `/login` | `lib/screens/registration_wizard_screen.dart`, `login_screen.dart` | ✅ done successfully |
| **MPIN** login pad | `/login` | MPIN field with eye toggle (login screen) | ✅ done successfully |
| Registration wizard: Mobile → Profile → Identity Verification (KYC) → Complete | `/register` → `/onboarding` | Wizard steps: mobile OTP → MPIN → e-KYC → farm details (KYC is a **fixed step** — the `enableKyc` true/false flag and toggle were removed) | ✅ done successfully |
| **Multi-persona selection at registration** (one account, multiple personas) | `/register` persona picker | Persona chip selector in the wizard MPIN step (farmer = primary ★); submitted via `registration/profile` `personas[]` + `persona-setup` `profiles[]` with server-type mapping (`ApiService.serverProfileType`) | ✅ done successfully (verified live 2026-11-28: `linkedProfiles` includes all selected personas after onboarding) |
| **Profile Switcher** — switch between linked personas | `/profiles` | `lib/widgets/profile_switcher_sheet.dart` (link + activate) | ✅ done successfully |
| Identity Verification / KYC — **DigiLocker flow**, KYC status page, **KYC nudge modal** | `/kyc`, `/kyc/callback`, `KycNudgeModal` | **"Login with DigiLocker"** in `lib/widgets/kyc_verification_card.dart` (session `method: digilocker` → opens `authorizationUrl` via `url_launcher` → polls `POST .../refresh` until verified; test-mode Approve/Deny helper via `POST .../provider-callback`); **KYC nudge modal** in `lib/screens/home_screen.dart`; **KYC status card** on the standalone `KycVerificationScreen` | ✅ done successfully (verified live 2026-11-28: create → refresh pending → provider approve → `verified` with `verifiedName` + `maskedAadhaar`; deny path → `denied`) |
| Session info (login time / last logout) & logout | profile menu | Profile screen → "Session Info" sheet (timestamps persisted in `StorageService`: login time on every auth, last logout survives `clearAll`); logout → `POST /v1/auth/logout` | ✅ done successfully |

Public / pre-login (§2.4): landing page, legal pages, login/register, public **Milk Bill** view (`/public/milk-bills/:token`), **Track Delivery** (`/track/:token`) — public milk-bill/tracking surfaces belong to modules `09`/`06`; the mobile pre-login entry remains the login screen.

**App entry routing (implemented + tested):** splash → session check → (1) logged-in user → selected persona dashboard (`HomeScreen` routes by `activeProfile`); (2) first-time app open (new `StorageService.hasLaunchedBefore` flag) → `LoginScreen(initialTab: 1)` Registration wizard; (3) returning logged-out user → `LoginScreen()` Login tab. Flag survives logout by design (a logged-out user is returning, not new). Covered by `test/splash_flow_test.dart` (3 routing tests) + updated `test/widget_test.dart` — **all tests pass**; `flutter analyze` clean; `flutter build web --release` ✓.

**Post-registration flow (aligned to the website, updated 2026-12-07):** after the wizard completes (`registration/profile` → `registration/complete` when a KYC session exists → farm details via the queueing `updateUserProfile` → `persona-setup`), the auto-created session is cleared (`StorageService.clearAll()` — same as the web's `logout()` before `/login`; the queued farm-details payload survives and syncs via `flushPendingProfileUpdate` after KYC) and the new user **lands directly on the Login tab** with a *"Registration successful! Please login with your MPIN."* snackbar (shown post-frame after navigation so it survives the route swap). They sign in with the phone + MPIN they just created (`POST /v1/auth/login`) → dashboard (or KycPendingScreen while `pendingKyc`). Verified live: fresh phone → OTP → profile → **MPIN login 200** (`pendingKyc`). Next cold start also routes to Login (the `hasLaunched` flag survives `clearAll`).

**Fixed bug — first-time registration failed with 409 "user registered already" (2026-12-07):** the wizard's final step called Path A `POST /v1/auth/onboard` first, but swagger scopes onboard to *"genuinely NEW phone number only"* — step 1's OTP verify (`/v1/auth/otp/verify` = find-or-create) had already created the account, so every registration 409'd `ACCOUNT_EXISTS`. Live-verified root cause and fix: final step now resumes the OTP-verified flow (idempotent `registration/profile` retry → `registration/complete` with the `kycs_*` session **before** the `/v1/users/me/*` calls, since the onboarding token is scoped out of them — 401 INVALID_TOKEN); `onboard` remains only for a lost-token genuinely-new number; its 409 → trilingual login guidance (`AuthStrings.errAlreadyRegistered`) + Login tab; `UserModel.registrationStatus` added to tell completed accounts (→ Login at step 1) from mid-registration ones (→ resume). Regression suite: `test/registration_onboard_conflict_test.dart` (4 widget tests — no-onboard happy path, 401→409 fallback, completed-account routing, pendingProfile resume). Live sweep: fresh → OTP → profile (`pendingKyc`) → MPIN login 200; resume re-submit idempotent.

**Removed as website-parity cleanup:** the login screen's dev-only preview buttons (Preview Farmer Landing / Preview Standalone KYC / Replay Splash) — the website login page has none of these. The website login (phone + MPIN/OTP, language selector, "Register New Farm Account" link) otherwise matches the mobile Login tab; the mobile Registration tab carries the full wizard.

**Forms (updated):** all hardcoded prefill values removed from login/registration (name/phone/MPIN/village/tehsil start empty) with English placeholder text; "Send OTP" is blocked until name is entered, "Secure Login" until a valid phone + MPIN are entered (`test/form_validation_test.dart`).

Theme: emerald `agri-600/800` + white cards, Inter + Noto Sans Devanagari — matches `images_reference/login/6273769698797229206.jpg` and `images_reference/registration/1.jpg`–`5.jpg`.

**Language policy (updated 2026-11-30):** **English is the app-wide default** — `StorageService.getLanguage()` falls back to `'en'` (was `'mr'`), login/KYC screens start in English, and every language-dependent default follows it (farmer service sheets default `lang: 'en'`, wizard sends `language: 'en'` to the API, KYC card `currentLanguage: 'en'`). The auth flow (login, registration wizard, KYC, nudge, session sheet) renders **English-only labels/placeholders/errors** — no mixed Hindi/Marathi text. Remaining post-login screens keep their bilingual-by-design tiles per `images_reference` and follow the language switcher (which still offers हिंदी/मराठी); `api_service.dart` demo data (Marathi mandi names) matches live APMC data and is not UI chrome.

**Fixed bug — Login tab invisible in English (2026-11-30):** the selected Login tab had a language-dependent background (`0xFFF2FAF4` when language was `'en'`) while keeping white text → white-on-near-white. The selected tab now always uses the emerald `primaryGreen` background with white text (matches the Registration tab), and the tab labels are localized via `_getLocalizedText` (`Login` / `+ Register` in English). Regression-covered by `test/form_validation_test.dart` ("login tab is clearly visible in English (white on green)").

**Verification (2026-11-28):** `flutter analyze` clean; `flutter build web --release` ✓; live end-to-end sweep — OTP → multi-persona `registration/profile` (`personas: [farmer, dairyManager, broker]` → `pendingKyc`) → KYC session verify → `registration/complete` → MPIN login → `kyc/me`, `kyc/status`, `profiles` (multi-persona linked), `dashboard/{type}`, `mpin/verify`, `refresh` — all passing. Golden flows unchanged: login → home, wizard → home (Path A onboard fallback intact), persona switch, KYC verify.

---

## Implementation Notes (2026-12-01) — Module 00 completion (commit `ca0d240`)

Profile photo, persona lifecycle (chosen-persona tracking + unlink), pendingKyc offline sync, profile-completion badge, land-unit entry, and auth localization.

**Files changed**
- `lib/screens/registration_wizard_screen.dart` — **no pre-selected default persona** (web parity with `RegisterPage`): the first persona tapped becomes the primary/active one; submit validates "Please select at least one persona". Added **land-area unit selector** (Acre / Guntha / Bigha) next to the land field — values are converted to acres before every API call. Completion records the actually-chosen personas via `StorageService.saveChosenPersonas` and sends the first-selected persona as primary in `PUT /v1/users/me/persona-setup`.
- `lib/utils/land_units.dart` — **new**: `LandUnit { acre, guntha, bigha }` with Maharashtra-biased factors (1 Acre = 40 Guntha, 1 Bigha = 0.625 Acre). Server stores acres only (no unit field in Swagger), so the unit is a client-side presentation concern: `toAcres()` before API calls, `fromAcres()` for display/entry; en/hi/mr labels; choice persisted via `StorageService.getLandUnitKey` and reused across wizard / edit profile / user details.
- `lib/services/storage_service.dart` — **chosen-persona tracking**: `saveChosenPersonas` / `addChosenPersona` / `getChosenPersonas` (`null` for pre-feature accounts). Survives logout by design so the filter works after re-login. **pendingKyc queues**: `savePendingProfileUpdate` / `getPendingProfileUpdate` / `clearPendingProfileUpdate` and `savePendingAvatarPath` / `getPendingAvatarPath` / `clearPendingAvatarPath`.
- `lib/services/api_service.dart` —
  - **Chosen-persona filter** (`_applyChosenPersonaFilter`): hides the farmer persona the server auto-links at registration when the user did not choose it (e.g. Women-Hub-only signup no longer shows Farmer in the switcher).
  - **Persona unlink**: `unlinkProfile(profileType)` → `DELETE /v1/users/me/profiles/{type}` (server profile-type mapping applied).
  - **pendingKyc profile-update queue**: `updateUserProfile` hitting the `pendingKyc` token scope (401 on `PUT /v1/users/me`, with refresh-retry) merges the edit locally and queues the payload; `flushPendingProfileUpdate()` replays it once KYC completes.
  - **Profile photo**: `uploadAvatarImage` → `POST /v1/uploads` (multipart field `files`) → absolute URL persisted via `PUT /v1/users/me` `{photoUrl}` (`updateProfilePhoto`); `absoluteMediaUrl` prefixes the API host for server-relative `/local-uploads/...` URLs. Avatars picked while `pendingKyc` are materialized to an on-device file and synced later by `flushPendingAvatar()`.
- `lib/widgets/user_avatar.dart` — **new**: `UserAvatar` widget rendering the user's `photoUrl` (network) with asset fallback; replaces the hardcoded `farmer_avatar.png` in the farmer-landing header and profile surfaces.
- `lib/widgets/profile_completion_badge.dart` — **new**: `ProfileCompletion` computes 0–100% from **9 editable profile fields** (name, email, state, district, village, land area > 0, soil type, irrigation type, active crops) **+ e-KYC verified = 10 items** — nothing fabricated to inflate the percentage. Tap opens Edit Profile, or the DigiLocker flow directly when only e-KYC remains; self-hides at 100%. KYC status fetched live via `GET /v1/kyc/me`. Mounted on `home_screen.dart` and `farmer_landing_screen.dart`.
- `lib/screens/profile/edit_profile_screen.dart` — photo change via `image_picker` (camera/gallery) → upload → save; pendingKyc path shows *"Photo saved on this device — it will sync once your KYC is complete"*; land-area field with unit selector; no fabricated fallbacks — skipped fields stay empty.
- `lib/screens/profile/user_details_screen.dart` — land area displayed in the user's chosen unit (stored acres → unit conversion).
- `lib/screens/kyc_pending_screen.dart` — after KYC approval: `completeRegistration(sessionId)` (only `kycs_…` sessions) upgrades the account to full token scope, then flushes the queued profile update and avatar, and the auto-linked-farmer removal applies.
- `lib/screens/home_screen.dart` — safety net: when `registrationStatus == 'completed'`, fire-and-forget `flushPendingProfileUpdate()` + `flushPendingAvatar()` (covers KYC completed on another device/session).
- `lib/l10n/auth_strings.dart` — **new**: `AuthStrings` localized strings (en/hi/mr) for the login form and registration wizard (labels, hints, buttons, validation errors). The website lists 9 supported languages; the remaining six can be added as translations are verified.
- `lib/models/user_model.dart` — `linkedProfiles` parsed once; `activeProfile` fallback chain `activeProfile → primaryProfile → first linked profile` (fresh login lands on the persona selected at registration); name no longer defaults to a fabricated `'Rajesh Kumar'`.
- `lib/screens/profile/payment_transactions_screen.dart` — **removed** (−545 lines; not part of the finalized frontend scope).
- `pubspec.yaml` — `image_picker: ^1.1.2` added; platform permissions: `CAMERA` (Android manifest), `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` (iOS Info.plist).
- `lib/screens/login_screen.dart`, `lib/screens/persona_landing_screen.dart`, `lib/widgets/kyc_verification_card.dart` — auth strings wiring, completion-badge mount, avatar/user-model alignment.

**New tests (6)** — `test/auth_strings_test.dart`, `test/land_units_test.dart`, `test/persona_unlink_test.dart` (chosen-persona filter incl. auto-linked-farmer hiding + unlink), `test/profile_completion_test.dart` (10-item percentage), `test/profile_photo_test.dart` (upload → save; pendingKyc on-device queue), `test/profile_update_queue_test.dart` (401 → refresh-retry → queue → flush).

**Verification (2026-12-01):** all six new test suites pass; pendingKyc queue round-trip (edit → local merge → KYC complete → flush → server state) covered by mock-client tests; wizard multi-persona validation covered.
