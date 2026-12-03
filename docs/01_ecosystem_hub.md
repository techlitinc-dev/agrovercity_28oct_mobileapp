# 01. Ecosystem Hub (common features — all personas)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

**Auth note:** all endpoints need `Authorization: Bearer <token>` from `POST /v1/auth/login` (persona + MPIN) or OTP flow.

**Labeling (mandatory):** feature names below use the website's exact `ECOSYSTEM_ITEMS` labels from `docs/13_web_canonical_labels.md` §15; app tile names are noted in parentheses where they differ.

App entry: menu sheet (`lib/models/menu_tool_item.dart` → `lib/widgets/menu_feature_views.dart`) + profile screens.

---

- [x] **Agri Market** (tile "Shopping Mall")
  - `GET /v1/products`, `GET /v1/products/{product_id}`, `GET/POST /v1/products/{product_id}/reviews`
  - `GET /v1/dairy-products`, `POST /v1/dairy-products/{product_id}/order`
  - `GET /v1/market/lots/browse`, `GET /v1/market/lots/{lot_id}`
- [x] **Courses** — `GET /v1/courses`, `GET /v1/courses/recommendations`, `GET /v1/courses/{course_id}`, `POST /v1/courses/{course_id}/enroll`, `GET /v1/courses/{course_id}/learn`, `POST /v1/courses/{course_id}/lessons/{lesson_id}/progress`, `GET /v1/courses/my-learning`
- [x] **Agriculture News & Audio** — `GET /v1/news`
- [x] **Payment & Transactions** (profile screen)
  - [ ] Wire real data: `GET /v1/payments/transactions`, `POST /v1/payments/order`, `POST /v1/payments/razorpay/order`, `POST /v1/payments/razorpay/verify`, `GET /v1/payments/{payment_id}/receipt.pdf`, `POST /v1/payments/{payment_id}/refund-request`
- [x] **Ratings & Reviews** (profile screen)
  - [ ] Wire real data: `POST /v1/ratings`, `GET /v1/ratings/mine`, `GET /v1/ratings/given`, `GET /v1/ratings/pending`, `POST /v1/ratings/{rating_id}/reply`
- [x] **Saved & Following** (profile screen)
  - [ ] Wire real data: `GET /v1/users/me/follows`, `POST/GET /v1/saved-searches`, `POST /v1/saved-searches/{search_id}/alerts`
- [~] **AI Analysis** (web canonical label; doc previously "AI Advisor", app tile "AI Analytics" + farmer AI Bot sheet)
  - `POST /v1/chatbot/messages`, `GET /v1/chatbot/history`, `GET /v1/chatbot/experts`, `POST /v1/chatbot/expert-handoff`, `GET/POST /v1/chatbot/expert-tickets/{ticket_id}/messages`
  - `GET /v1/advisory/articles`, `GET /v1/advisory/pest-radar`, `POST /v1/ai-power/advisory/spray-window`, `GET /v1/ai-analysis`
- [x] **Government Schemes** — `GET /v1/schemes`, `GET /v1/schemes/matches`, `GET /v1/schemes/{scheme_id}`, `POST /v1/schemes/{scheme_id}/apply`, `POST /v1/schemes/deadline-reminders`
- [~] **Climate** (web canonical label; doc previously "Climate & Water", stub tile added)
  - `GET /v1/weather`, `GET /v1/water/schedule`, `GET /v1/water/groundwater`, `GET /v1/water/canal-rotation`, `POST /v1/water/pmksy-calculator`
  - `GET /v1/climate/carbon-potential`, `GET /v1/climate/resilient-varieties`, `POST /v1/climate/enrollments`
- [x] **My Land Records (7/12)** — `GET /v1/land-records/search`, `GET /v1/land-records/{record_id}/pdf`, `POST /v1/land-records/{record_id}/import`
- [x] **My Diary** — `GET/POST /v1/diary/entries`, `PUT/DELETE /v1/diary/entries/{entry_id}`, `POST /v1/diary/entries/{entry_id}/photos`, `POST /v1/diary/receipt-scan`, `GET /v1/diary/analytics/summary`, `GET /v1/diary/report`
- [x] **AI Crop Scanner** — `POST /v1/advisory/disease-scan`, `GET /v1/advisory/disease-scans`, `DELETE /v1/advisory/disease-scans/{scan_id}`
- [x] **Tree Plantation** — `GET /v1/tree/biofuel`, `GET /v1/tree/schemes`, `GET /v1/tree/species-suitability`, `POST /v1/tree/plantations`, `GET /v1/tree/plantations/mine`, `POST /v1/tree/plantations/{plantation_id}/logs`, `POST /v1/tree/carbon/estimate`, `GET /v1/tree/ngos`, `POST /v1/tree/ngos/{ngo_id}/sapling-request`
- [x] **Invite & Earn** (tile "Refer & Earn") — `GET /v1/referrals/summary`, `POST /v1/referrals/invite`, `GET /v1/referrals`
- [x] **Ads & Promotions** (tile "Advertisement") — `GET /v1/ads/active`, `POST /v1/ads`, `GET /v1/ads/mine`, `GET /v1/ads/{ad_id}/analytics`, `POST /v1/ads/{ad_id}/click`, `POST /v1/ads/{ad_id}/impression`
- [x] **Profit & Loss** — `GET /v1/pnl/dashboard`, `GET /v1/pnl/summary`, `GET /v1/pnl/crops`, `POST /v1/pnl/crops/{crop_id}/expenses`, `POST /v1/pnl/break-even`, `GET /v1/pnl/report.pdf`
- [x] **Coins & Rewards** (tile "Kisan Coins") — `GET /v1/gamification/status`, `GET /v1/gamification/ledger`, `GET /v1/gamification/rewards`, `POST /v1/gamification/redeem`, `GET /v1/gamification/leaderboard`
- [~] **Women Hub** (stub tile added → points to Woman Hub persona module)
  - Discovery side: `GET /v1/women-hub/businesses`, `GET /v1/women-hub/businesses/{business_id}`, `POST /v1/women-hub/businesses/{business_id}/orders`, `POST /v1/women-hub/businesses/{business_id}/enquiries`, `GET /v1/women-hub/orders`

---

## App Design & Theme

Reference images: `images_reference/menu/menu.png` (All Tools grid), `images_reference/app_themeimg.jpg` (market/course card theme), `images_reference/userprofile/user_profile.png` (profile screens). Shared tokens: `docs/12_app_design_theme.md`.

- **All Tools sheet:** dark emerald header (logo badge + `AGROVERCITY` + language pill), bottom sheet with drag handle, title `AGROVERCITY: (All Tools) ×`, 4-column grid of white rounded tiles — pastel icon square + Devanagari title + English subtitle. Selected tile gets mint `#EAF7EE` fill + green outline (e.g. Shopping Mall).
- **Tile pastel palette:** mint `#E0F2E9`, amber `#FFF3E0`, sky `#E1F5FE`, rose `#FCE4EC`, green `#E8F5E9`, gold `#FFF8E1`, lavender `#EDE7F6`, cyan `#E0F7FA`, teal `#E0F2F1`, pink `#FFEBEE`, indigo `#E8EAF6`.
- **Agri Market / Courses / News screens** (`app_themeimg.jpg` style): greeting header (avatar + "Good Morning"), rounded search pill with mic, category icon row (Seeds / Vehicles / Fertilizers / Insecticide / Tools), yellow promo banner (`Hot Offer · 50% OFF · Get Discount`), `Popular Goods / See all` product cards with rating pill, delivery time and `Free delivery` tag, green bottom tab bar.
- **Profile screens** (payments, ratings, saved & following — `user_profile.png` pattern): mint scaffold, centered `Agrovercity` app bar with back + logout, circular avatar with camera/edit badges, name + `Selected Persona` chip, white list rows (Personal Detail, Edit Profile, Document, My Farm, Language, Support & Help) with pastel icons and chevrons.
- **AI Bot:** floating circular green FAB with sparkles (bottom-nav center notch) opening the agronomist chat sheet — rounded bubbles, green send CTA, bilingual prompts.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §2.2–§2.4)

**Ecosystem Hubs (§2.3)** — the 16 sidebar shortcuts shown to every persona; the mobile All Tools menu mirrors them:

| Web hub | Web route | Mobile tile |
| :--- | :--- | :--- |
| AI Analysis | `/ai-analysis` | AI Analytics tile |
| AI Crop Scanner | `/community/scan` | AI Scanner tile |
| Agri Market / Krishi Mall (catalog, product detail, cart & checkout, wishlist, buyer orders) | `/mall`, `/mall/product/:id`, `/mall/cart`, `/mall/wishlist`, `/mall/orders` | Shopping Mall tile |
| Courses (Gurukul Academy catalog — student side) | `/academy`, `/academy/my-learning` | Courses / My Learning tiles |
| Agriculture News & Audio | `/community/news` | News & Audio tile |
| Government Schemes | `/farmer/schemes` | Govt Schemes tile |
| **Climate** (water/weather) | `/farmer/water` | Climate & Water tile (to be renamed "Climate" per `docs/13`) |
| My Land Records (7/12) | `/farmer/712` | 7/12 Land Records tile |
| My Diary | `/farmer/diary` | Diary tile |
| Tree Plantation | `/community/trees` | Tree Plantation Hub tile |
| Ads & Promotions | `/ads` | Advertisement tile |
| Profit & Loss (P&L) | `/farmer/pnl` | P&L tile |
| Coins & Rewards (Kisan Coins wallet) | `/community/coins` | Kisan Coins tile |
| Ratings & Reviews center | `/ratings` | Profile → Ratings |
| Saved & Following | `/saved` | Profile → Saved |
| Invite & Earn (referrals) | `/farmer/referrals` | Refer & Earn tile |

> **Transporter exception (§2.3):** My Diary, Ads & Promotions, and Ratings & Reviews are hidden from the transporter's menu (routes still exist for deep links) — mirror this hiding rule in the mobile menu.

**Global App Shell (§2.2)** — mirrored in the mobile shell: **language selector (9 languages)**, Notification Center popup + inbox page (`/notifications`), Chat page + chat alerts (`/chat`), floating **AI Chatbot drawer**, Profile page, Settings, Support Center, Billing, Address Book (`/profile/addresses`), session info & logout, mobile **Bottom Navigation: Home · Mandi · Trade · Market · Kisan AI** (web tabs; mobile keeps its sculpted Switch Persona | AI Bot | All Tools bar per `images_reference/farmer_personna/`).

**Public / pre-login (§2.4):** landing page, legal pages, public Milk Bill (`/public/milk-bills/:token`), Track Delivery (`/track/:token`).

Note: the xlsx-era "Payment & Transactions" checklist item lives under the app-shell **Billing** surface on the web; "Women Hub" is a persona module (`docs/03`), not an ecosystem hub.
