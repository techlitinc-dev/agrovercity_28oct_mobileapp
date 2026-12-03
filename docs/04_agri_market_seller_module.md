# 04. Agri Market Seller Module (persona key: `seller`, tile title "Vyapari")

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §9 (verbatim, as-is); the app renders these labels.

---

- [~] **Dashboard** (web canonical label; doc previously "Seller Dashboard") — `GET /v1/seller/dashboard`, `GET /v1/seller/cashflow`, `GET /v1/seller/forecast`
- [~] **Shop Profile** (web canonical label; doc previously "Seller Profile & Shop KYC") — `GET/PUT /v1/seller/profile` + common KYC (`/v1/kyc/*`)
- [~] **My Products** (web canonical label; doc previously "My Products / Inventory") — `POST/GET /v1/seller/products`, `PUT /v1/seller/products/{product_id}`
- [~] **Stock Management** — `GET/POST /v1/seller/stock`, `POST /v1/seller/stock/{stock_id}/adjust`, `POST /v1/seller/stock/from-purchase/{purchase_id}`
- [~] **Orders Received** — `GET /v1/seller/orders`, `PATCH /v1/seller/orders/{order_id}/status`, `POST/GET /v1/seller/bulk-orders`
- [~] **Offers & Discounts** — `POST /v1/seller/rates`, `PATCH /v1/seller/rates/{rate_id}`, `GET /v1/seller/rates/my`
- [~] **Enquiry Management** — `GET /v1/seller/buyers`, `GET /v1/seller/buyer-directory`
- [~] **Quotation Management** — procurement quotes: `GET/POST /v1/seller/procurement`, `POST /v1/seller/procurement/{lot_id}/pay`, `POST /v1/seller/procurement/{lot_id}/payment-status`, `GET /v1/seller/procurement/mine`
- [~] **Sales Reports** (web routed extras: Earnings, Reviews, Reports, Insights) — `POST/GET /v1/seller/sales`, `GET /v1/seller/sales/{sale_id}/invoice.pdf`, `GET /v1/seller/settlements`, `GET /v1/seller/gst-reports`, `GET /v1/seller/tds-statements`, `GET /v1/seller/ledgers`

Out of frontend scope (not listed in `mainfeatures.md` §3.8): Bulk Pricing & Product Variants — `POST /v1/seller/rates` (tiered rates), `POST/GET /v1/seller/bulk-orders`.

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Vyapari persona tile — amber `#F57C00` on `#FFF3E0`), `images_reference/menu/menu.png` (Mandi Prices / बाजारभाव tile — canonical per `docs/13`, app tile "Live Mandi Prices" — `#D81B60` / `#FFEBEE`, Profit & Loss tile `#FB8C00` / `#FFF3E0`). Shared tokens: `docs/12_app_design_theme.md`.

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

**Routed extras (active on web, outside the sidebar menu):** Earnings (`/agriMarketSeller/earnings`), Reviews (`/agriMarketSeller/reviews`), Reports (`/agriMarketSeller/reports`), Insights (`/agriMarketSeller/insights`) — these cover the "Sales Reports" checklist item above.

**API note:** the web app uses the dedicated `/v1/agri-market-seller/*` family (shop, products, stock entries/movements, orders + dispatch, enquiries, quotations, coupons) — prefer it over the older `/v1/seller/*` family for new wiring.

Theme: amber accent (`#F57C00` / `#FFF3E0`) per the Vyapari persona tile in `images_reference/profile_switch/profile_switch.png`.
