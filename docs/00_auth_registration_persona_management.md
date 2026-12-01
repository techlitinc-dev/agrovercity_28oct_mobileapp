# 00. Auth, Registration & Persona Management (foundation)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

Feature scope source: `mainfeatures.md` (finalized personas & frontend features)

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

**Auth note:** all endpoints need `Authorization: Bearer <token>` from `POST /v1/auth/login` (persona + MPIN) or OTP flow. Persona activation: `POST /v1/users/me/profiles/{profile_type}/activate` with `profile_type` ∈ `farmer`, `seller`, `transporter`, `womenShg`, `equipmentOwner`, `instructor`, `landlord`, `milkVendor`, `vyapari`.

---

- [x] Phone check / login / MPIN — `POST /v1/auth/check`, `POST /v1/auth/login`, `POST /v1/auth/mpin/verify` — ✅ **done successfully** (verified live 2026-11-28: check/login return tokens; `mpin/verify` → `{"ok":true}`; wired in `lib/services/api_service.dart` → `checkPhone`, `loginWithPhoneMpin`, `verifyMpin`)
- [x] OTP — `POST /v1/auth/otp/send`, `POST /v1/auth/otp/verify` — ✅ **done successfully** (verified live: send returns `otpSessionId` + test-mode `devOtp`; verify returns onboarding/full token pair and is persisted via `StorageService.saveAuthData`)
- [x] Registration wizard — `POST /v1/auth/register`, `POST /v1/auth/registration/profile`, `POST /v1/auth/registration/complete` — ✅ **done successfully** (verified live: `registration/profile` with `mpin` → `registrationStatus: pendingKyc`; `registration/complete` with the KYC session id → HTTP 200 + full token pair, MPIN login works afterwards. Wizard wires profile submit at the MPIN step and complete after KYC, with Path A `/v1/auth/onboard` as resilient fallback. Note: `/v1/auth/register` is implemented in `ApiService.registerWithFirebase` but the server requires a genuine Firebase `idToken` — the app uses the OTP/onboard path instead)
- [x] Token refresh / logout — `POST /v1/auth/refresh`, `POST /v1/auth/logout` — ✅ **done successfully** (verified live: refresh rotates the token pair and is persisted by `ApiService.refreshAccessToken`; logout → `{"ok":true}` and is called from the profile screen log-out button via `ApiService.logout`)
- [x] Profile list / switch / activate — `GET /v1/users/me/profiles`, `POST /v1/users/me/profiles/{profile_type}/activate` — ✅ **done successfully** (verified live. Server activation expects server profile types — app keys are mapped via `ApiService.serverProfileType` (`vyapari`→`broker`, `milkVendor`→`dairyManager`) and responses are normalized back via `ApiService.appPersonaKey` + `PersonaOption.findByKey`)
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
- Link/activate/dashboard profile types are server-side names: `broker` (= vyapari), `dairyManager` (= milkVendor), `farmLandlord`, `womenHub`; app aliases are rejected (`INVALID_PROFILE_TYPE` / `PROFILE_NOT_LINKED`).
- `/v1/auth/registration/complete` only accepts the onboarding token and a `pendingKyc` registration state; on success it returns the final token pair and revokes the onboarding token. The success path can be slow (>15 s) — the app time-boxes it to 12 s and treats timeout as non-fatal.
- `/v1/kyc/cases` requires a full (non-onboarding) token; during fresh registration the receipt upload silently skips and can be re-run later from an authenticated session.
- KYC session `method` must be `aadhaar_okyc` or `digilocker`.
- Test mode: OTP endpoints return `devOtp` in the response; `GET /v1/kyc/me` reports `testMode: true`, `provider: mock`.

**Verification** — `flutter analyze`: no issues. `flutter build web --release`: ✓ built. Live API sweep (fresh phone → OTP → registration/profile → KYC verify → registration/complete → MPIN login → KYC case + upload → persona link/activate/dashboard/refresh/logout): all passing. Pre-existing note: `test/widget_test.dart` ("App renders login screen") was already failing before this change — the app boots into `SplashScreen`, so the login-screen expectation is outdated.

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

**Post-registration flow (aligned to the website, 2026-11-30):** after the wizard completes (`onboard` → `updateProfile` → `persona-setup` → `registration/complete`), the auto-created session is cleared (`StorageService.clearAll()` — same as the web's `logout()` before `/login`) and the new user **lands directly on the Login tab** with a *"Registration successful! Please login with your MPIN."* snackbar. They sign in with the phone + MPIN they just created (`POST /v1/auth/login`) → dashboard. Verified live: fresh phone → register (DigiLocker approve) → complete → **MPIN login 200**. Next cold start also routes to Login (the `hasLaunched` flag survives `clearAll`).

**Removed as website-parity cleanup:** the login screen's dev-only preview buttons (Preview Farmer Landing / Preview Standalone KYC / Replay Splash) — the website login page has none of these. The website login (phone + MPIN/OTP, language selector, "Register New Farm Account" link) otherwise matches the mobile Login tab; the mobile Registration tab carries the full wizard.

**Forms (updated):** all hardcoded prefill values removed from login/registration (name/phone/MPIN/village/tehsil start empty) with English placeholder text; "Send OTP" is blocked until name is entered, "Secure Login" until a valid phone + MPIN are entered (`test/form_validation_test.dart`).

Theme: emerald `agri-600/800` + white cards, Inter + Noto Sans Devanagari — matches `images_reference/login/6273769698797229206.jpg` and `images_reference/registration/1.jpg`–`5.jpg`.

**Language policy (updated 2026-11-30):** **English is the app-wide default** — `StorageService.getLanguage()` falls back to `'en'` (was `'mr'`), login/KYC screens start in English, and every language-dependent default follows it (farmer service sheets default `lang: 'en'`, wizard sends `language: 'en'` to the API, KYC card `currentLanguage: 'en'`). The auth flow (login, registration wizard, KYC, nudge, session sheet) renders **English-only labels/placeholders/errors** — no mixed Hindi/Marathi text. Remaining post-login screens keep their bilingual-by-design tiles per `images_reference` and follow the language switcher (which still offers हिंदी/मराठी); `api_service.dart` demo data (Marathi mandi names) matches live APMC data and is not UI chrome.

**Fixed bug — Login tab invisible in English (2026-11-30):** the selected Login tab had a language-dependent background (`0xFFF2FAF4` when language was `'en'`) while keeping white text → white-on-near-white. The selected tab now always uses the emerald `primaryGreen` background with white text (matches the Registration tab), and the tab labels are localized via `_getLocalizedText` (`Login` / `+ Register` in English). Regression-covered by `test/form_validation_test.dart` ("login tab is clearly visible in English (white on green)").

**Verification (2026-11-28):** `flutter analyze` clean; `flutter build web --release` ✓; live end-to-end sweep — OTP → multi-persona `registration/profile` (`personas: [farmer, dairyManager, broker]` → `pendingKyc`) → KYC session verify → `registration/complete` → MPIN login → `kyc/me`, `kyc/status`, `profiles` (multi-persona linked), `dashboard/{type}`, `mpin/verify`, `refresh` — all passing. Golden flows unchanged: login → home, wizard → home (Path A onboard fallback intact), persona switch, KYC verify.
