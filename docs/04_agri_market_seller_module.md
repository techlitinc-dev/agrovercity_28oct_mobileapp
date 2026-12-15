# 04. Agri Market Seller Module (persona key: `agriMarketSeller` — canonical web ID per `mainfeatures.md` §1; missing from the app roster, see `gapmodule0.md`. The app tile currently labelled "Vyapari" with key `seller` actually maps to Agri Vyapari — see `07`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Agri Market Seller console (`/agriMarketSeller*` — Dashboard, Shop Profile, My Products, Stock Management, Orders Received, Enquiry Management, Quotation Management, Offers & Discounts) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.8. (The routed extras **Earnings / Reviews / Reports / Insights** were shipped then **removed 2026-12-14** — routed extras on the web, not sidebar items; the app removed the 4 landing tiles + See-all entries, `persona_menu.dart` items, router mappings, the `/ams-earnings|reviews|reports|insights` dev routes, the 4 page files and the exclusively-used AMS9-AMS12 API methods.)

> **Persona activation (fixed 2026-12-08):** the server profile type is exactly **`agriMarketSeller`** (`POST /v1/users/me/profiles/agriMarketSeller/activate`). `switchPersona` previously fuzzy-matched it to `seller` (contains `'seller'`), activating the wrong Vyapari profile so the AMS farmer-layout home never opened; exact app keys now pass through untouched (the 409 `PROFILE_ALREADY_LINKED` on re-link was already handled and is benign console noise). Regression cover: `test/persona_switch_routing_test.dart`.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: the **`agriMarketSeller` persona is now in the app roster** (`lib/models/persona_option.dart`, canonical label "Agri Market Seller" — gapmodule0 gap #1 fixed); its home is **`AmsLandingScreen`** (`lib/screens/agri_market_seller/ams_landing_screen.dart`, 2026-12-07) — the Farmer landing layout end-to-end: shared emerald brand header (Live Data pill, language chip, avatar → profile, notifications, ProfileCompletionBadge, search pill), promo banner carousel + dots, **All Services** header + See-all sheet, service-card grid of the **8 canonical surfaces** (3 per row × 3 rows — Live Hub / KYC / Catalog / Inventory / Dispatch / Inbox / Quotes / Coupons badges, amber `#F57C00` accents; Payout / Ratings / Sales / AI went with the 2026-12-14 removal), a **My Seller Profile** context card (AgriCoins + live `GET /v1/agri-market-seller/dashboard` Revenue/Orders/Products), and the sculpted bottom nav — **Switch Persona** (farmer → FarmerLandingScreen, womenShg → WomanHubLandingScreen, other personas → PersonaLandingScreen), floating **AI Bot** (assistant sheet), **All Tools** (ecosystem menu sheet). `HomeScreen` routes `agriMarketSeller` here and all persona landings' switch callbacks route back. Dev routes `/#/ams-dashboard`, `/#/ams-shop`, `/#/ams-products`, `/#/ams-stock`, `/#/ams-orders`, `/#/ams-enquiries`, `/#/ams-quotations`, `/#/ams-coupons` (the `/ams-earnings|reviews|reports|insights` routes removed 2026-12-14). Playwright suite `test_agri_market_seller.py` (live CRUD — **33/33 on 2026-12-14** after the Earnings/Reviews/Reports/Insights section removal; 40/40 on 2026-12-07 before it, twice, after content-marker wait hardening); widget suites `test/agri_market_seller_test.dart` (10 tests across the 8 surfaces, 2026-12-14) and `test/ams_landing_test.dart` (5 tests: farmer-layout rendering with live dashboard values, 8-tile card navigation, See-all sheet, All Tools menu, AI Bot sheet).
> **2026-12-15 reliability pass:** create forms start **empty** with per-field trilingual hints (product form, quotation line items; required fields validate on Save), and the products list renders the shared `LoadErrorState` (message + Retry) on load failure instead of a silent empty screen — `ApiService.lastLoadError('ams.products')`, 8 s `listTimeout` (pattern in docs/02 intro).

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §9 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `AmsDashboardPage` (`/agriMarketSeller` `DashboardView` parity): Revenue / Orders received / Products stat tiles, **Alerts** (Low stock · Out of stock), **Ad performance** (Campaigns · Impressions · Clicks), **Orders by status** chips — `GET /v1/agri-market-seller/dashboard`
- [x] **Shop Profile** — `AmsShopProfilePage` (`ShopProfileView` parity): "Seller Profile & Shop" form (Shop name* "Amit Agro Shop", Bank name, IFSC with format validation "SBIN0001234", Bank account number, Delivery area "Baramati, Pune district", Pickup address, Documents comma-separated vault IDs) → `PUT /v1/agri-market-seller/shop`; **Added seller profiles (N)** directory with "Your shop" badge (`GET …/shops`)
- [x] **My Products** — `AmsProductsPage` (`ProductsView` parity): **New product** form (Title*, Category*, Unit* "bag / kg / litre", MRP ₹*, Selling price ₹* with live "Selling price must not exceed MRP." validation, Opening stock*, Min/Max order qty, Low-stock alert at) → `POST /v1/my-products`; product cards (MRP/Selling line, stock / Low stock / Out of stock chips) + Delete (`DELETE /v1/my-products/{id}`); empty "No products yet."
- [x] **Stock Management** — `AmsStockPage` (`StockView` parity): **Stock in / out entry** (Product, Kind: Stock in / Stock out / Adjust to count, Quantity*, Reason "fresh batch / damaged / physical count") → `POST …/stock/entries`; Low-stock alerts; Current stock rows; Stock movements list (+/− rows) — `GET …/stock`, `GET …/stock/movements`
- [x] **Orders Received** — `AmsOrdersPage` (`OrdersView` parity): status bucket chips (All · placed · confirmed · shipped · out_for_delivery · delivered · cancelled; "No orders in this bucket."), order cards (Ordered items, Total, Buyer, Delivery address, Payment, Dispatch, Status history), actions **Accept order / Reject / Mark packed / Mark shipped** (`POST …/orders/{id}/action`) + **Dispatch** form (Delivery partner, Tracking reference → `PUT …/orders/{id}/dispatch`)
- [x] **Enquiry Management** — `AmsEnquiriesPage` (`EnquiriesView` parity): Search (ID / name / product) + From/To date filters, **Respond** ("Your response to the farmer…" → `POST …/enquiries/{id}/respond`) and **Convert to order** (`POST …/enquiries/{id}/convert`)
- [x] **Quotation Management** — `AmsQuotationsPage` (`QuotationsView` parity): **New quotation** (Item*, Unit price ₹*, Quantity*, Discount ₹, Taxes ₹, Valid until, Buyer user ID optional) → `POST …/quotations`; Search (number / ID / buyer / item) + From/To dates; cards with number, status, price math (₹unit × qty − discount + taxes = total)
- [x] **Offers & Discounts** — `AmsCouponsPage` (`CouponsView` parity): **Create coupon** (CODE*, Discount %*, Valid until) → `POST …/coupons`; **Product offers** per product (No offer / Offer price ₹ / Discount % → `PUT …/products/{id}/pricing`, clearable)

Out of frontend scope (not listed in `mainfeatures.md` §3.8): Bulk Pricing & Product Variants — `POST /v1/seller/rates` (tiered rates), `POST/GET /v1/seller/bulk-orders`.

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Vyapari persona tile — amber `#F57C00` on `#FFF3E0`), `images_reference/menu/menu.png` (Mandi Prices / बाजारभाव tile — canonical per `docs/13`, app tile aligned — `#D81B60` / `#FFEBEE`, Profit & Loss tile `#FB8C00` / `#FFF3E0`). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** warm amber/orange accent (`#F57C00` / `#FFF3E0`) for seller CTAs and highlights; shared emerald brand header.
- **Dashboard:** stat cards (today's sales, pending orders, stock alerts) as pastel tiles; yellow promo-style banner (`Hot Offer` pattern) for offers & discounts.
- **Inventory / orders:** white rounded list rows with pastel icon squares and status pills — green = active/in-stock, amber = pending/low-stock, rose = out-of-stock; `+ Add Product` emerald gradient CTA.
- **Quotations & rates:** tiered-rate cards with editable price rows; bulk-order badges.
- **Sales reports:** table/cards with green positive and rose negative deltas; invoice rows with PDF download action (list-row style from `userprofile/user_profile.png`).

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.8)

The web **Agri Market Seller** menu defines the active options — mobile persona grid mirrors it:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/agriMarketSeller` | Seller Dashboard |
| Shop Profile — e-market shop setup | `/agriMarketSeller/shop` | Seller Profile & Shop KYC |
| My Products — product listings | `/agriMarketSeller/products` | My Products / Inventory |
| Stock Management | `/agriMarketSeller/stock` | Stock Management |
| Orders Received | `/agriMarketSeller/orders` | Orders Received |
| Enquiry Management | `/agriMarketSeller/enquiries` | Enquiry Management |
| Quotation Management | `/agriMarketSeller/quotations` | Quotation Management |
| Offers & Discounts — coupons | `/agriMarketSeller/coupons` | Offers & Discounts |

**Routed extras (removed from the app 2026-12-14):** Earnings, Reviews, Reports, Insights were active on the web only as unlinked routes (`/agriMarketSeller/{earnings,reviews,reports,insights}`) — never sidebar items. The app shipped them as extra persona surfaces, then removed them per user decision (page files + AMS9-AMS12 APIs deleted). The web routes stay registered on the website like other unlinked extras.

**API note:** the web app uses the dedicated `/v1/agri-market-seller/*` family (shop, products, stock entries/movements, orders + dispatch, enquiries, quotations, coupons) — the app does too (AMS1–AMS12 in `api_service.dart`), plus `POST/DELETE /v1/my-products` for product create/delete (web `ProductsView` parity). Server truths found during live testing: the family is **role-gated** (`FORBIDDEN_ROLE` for other personas → the app uses a dedicated `agriMarketSeller` session, `ensureAmsAuth`, same pattern as the mandi market token); **quotations** require `items[{title, unitPricePaisa, quantity}]` + `validUntil` with discount/taxes in **paise** (the web form's `title/unitPrice/quantity` fields are stale); **coupons** require `validUntil` (auto-defaulted to +30 days); `GET …/quotations` currently returns **HTTP 500 once any quotation exists** (backend serializer bug — the app degrades to the empty state; creation works, 201).

Theme: amber accent (`#F57C00` / `#FFF3E0`) per the Vyapari persona tile in `images_reference/profile_switch/profile_switch.png`.
