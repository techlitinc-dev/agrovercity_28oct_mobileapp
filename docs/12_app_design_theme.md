# 12. App Design & Theme System (from `images_reference/`)

Single source of truth for the visual identity of every module (see files `00`–`10`). All screens must follow this system. Reference assets live in `images_reference/` and are packaged in the app under `assets/images/` + `assets/videos/`.

**Feature-parity reference:** the web app at `http://65.20.92.22:5173/` (AGROVERCITY — Complete Digital Agritech Platform) defines the canonical feature/options structure per persona (sidebar menus + routes). Mobile modules mirror those options with the theme below — full policy in `docs/11` §Scope & Parity Policy (every web page/tab/option in scope per `mainfeatures.md` §1–§3; §4 appendix surfaces excluded).

---

## 0. Web App Design Tokens (`http://65.20.92.22:5173`)

The web platform's Tailwind palette — aligns 1:1 with the `images_reference/` emerald/harvest theme:

| Web token | Scale | Maps to mobile token |
| :--- | :--- | :--- |
| `agri` (primary green) | `50 #f0fdf4` · `100 #dcfce7` · `200 #bbf7d0` · `300 #86efac` · `400 #4ade80` · `500 #22c55e` · `600 #16a34a` · `700 #15803d` · `800 #166534` · `900 #14532d` · `950 #052e16` | `agri-800 #166534` = web `theme-color` ≈ deep forest header; `agri-600 #16a34a` ≈ primary emerald `#2E7D32`; `agri-50 #f0fdf4` ≈ mint scaffold `#F4F9F4` |
| `harvest` (amber) | `50 #fffbeb` … `500 #f59e0b` … `900 #78350f` | Promo banner yellow / Kisan Coins gold `#FFF8E1` / `#FFA000` |
| `earth` (soil brown) | `50 #fdf8f6` … `500 #bfa094` … `900 #43302b` | Terracotta/sand service cards `#F8EFEA` |
| Fonts | Inter (UI) + Noto Sans Devanagari (हिंदी/मराठी) | Same pairing used in the Flutter app (`google_fonts`) |
| Scaffold | `bg-slate-50`, selection `agri-500` | Off-white/mint scaffold |

Web layout patterns to mirror on mobile: left **Sidebar** with per-persona sections (persona menu + shared "Ecosystem Hubs" section), **BottomNav** on small screens, page-identity bar showing the selected menu label, KYC nudge modal, AI chatbot drawer, notification center.

---

## 1. Brand Identity

| Element | Reference asset | Notes |
| :--- | :--- | :--- |
| Primary logo | `images_reference/logo_cropped.png` | Rounded-square deep-emerald badge: white "A" monogram with leaf, globe with green continents, green field rows, ™ mark. Wordmark "Agrovercity" with leaf accent + tagline `LEARN • GROW • FEED THE WORLD`. |
| Splash animation | `images_reference/logo_splashscreen.mp4` | Animated logo reveal with floating green leaf particles. App-launch splash: badge emergence → full branding → fade transition to Login/Home, tap-to-skip. |
| Auth brand lockup | `images_reference/login/6273769698797229206.jpg` | `AGROVERCITY` wordmark + bilingual tagline `कृषी डिजिटल सेतू` under the logo badge. |
| Theme mood board | `images_reference/app_themeimg.jpg` | "AgriNest — Smart Farming Companion" clean-card theme: white rounded cards on soft mint scaffold, green CTAs, yellow promo banners, category icon rows, green bottom tab bar. |
| Farmer landing | `images_reference/farmer_personna/Gemini_Generated_Image_cc0kuxcc0kuxcc0k.png` | High-fidelity farmer home: emerald gradient header, promo carousel, 3×2 pastel services grid, sculpted bottom nav with AI Bot FAB. |
| All Tools menu | `images_reference/menu/menu.png` | Dark emerald header + bottom sheet with 4-column grid of 15 pastel tool tiles (bilingual labels). |
| Profile switcher | `images_reference/profile_switch/profile_switch.png` | Current-persona card + 7 selectable persona tiles with pastel icon squares and radio buttons. |
| User profile | `images_reference/userprofile/user_profile.png` | Mint scaffold, circular avatar with edit badges, persona chip, white list rows with pastel icons + chevrons. |
| Registration wizard | `images_reference/registration/1.jpg` – `5.jpg` | OTP registration card, step indicator chips, MPIN security step, farm/crop step, e-KYC. |

---

## 2. Color Palette

### Core brand greens
| Token | Hex | Usage |
| :--- | :--- | :--- |
| Primary emerald | `#2E7D32` | Primary actions, active states, brand text |
| Forest green | `#388E3C` | Gradient mid-stop, headers |
| Lush green | `#43A047` | Gradient end-stop, CTAs |
| Deep forest | `#1B5E20` / dark header green | App bar in menu / profile-switcher screens |
| Live pulse | `#00E676` | "Live Data" badge dot, online indicators |
| Brand surface | `#EAF7EE` / `#EBF7EE` | Selected tile fill, current-persona card, mint scaffold tint |

### Pastel tile backgrounds + icon accents
| Background | Accent | Used by |
| :--- | :--- | :--- |
| `#E0F2E9` mint | `#1E7B44` | Shopping Mall, Crop Health |
| `#FFF3E0` / `#FFF3E3` peach | `#F57C00` | Courses, Vyapari, Market Prices, My Crops |
| `#E1F5FE` sky | `#0288D1` | My Learning, Transporter, Diary, Weather Advisory |
| `#FCE4EC` rose | `#C2185B` / `#D81B60` | Agriculture News & Audio, Woman Hub, Mandi Prices / बाजारभाव (`#FFEBEE`; app tile aligned) |
| `#E8F5E9` soft green | `#2E7D32` | Tree Plantation, Nursery |
| `#FFF8E1` gold | `#FFA000` | Coins & Rewards, Mandi ticker, promo banners (`#FFC107` family) |
| `#EDE7F6` lavender | `#673AB7` / `#5E35B1` | Refer & Earn, Customer, AI Analytics (`#E0F7FA` / `#0097A7` alt) |
| `#E0F7FA` cyan | `#0277BD` / `#0097A7` | Govt Schemes, Teacher |
| `#E0F2F1` teal | `#00897B` | 7/12 Land Records, Landlord |
| `#E8EAF6` indigo | `#3F51B5` | AI Scanner |
| `#F3E5F5` lilac | `#7B1FA2` | Equipment Owner |
| `#FCEEEF` / `#F8EFEA` rose/sand | — | AI Doctor, My Produce |

### Functional colors
- Promo banner yellow with dark text (`Hot Offer · 50% OFF · Get Discount`)
- White cards on off-white/mint scaffold (`#F4F9F4` family)
- Positive deltas green, negative deltas rose; status pills: green = active, amber = pending, rose = error/out-of-stock

---

## 3. Typography & Language

- Trilingual: **EN / हिंदी / मराठी**, switchable on-the-fly via language pill (`🌐 मराठी ▾`, `english`, `MR`) pinned top-right.
- Bilingual label pattern everywhere: **Devanagari title + English subtitle** (menu tiles, service cards, registration steps, buttons like `लॉगिन (Login)`).
- **Feature/page label strings are canonical per `docs/13_web_canonical_labels.md`** (website `navItems.ts` verbatim — e.g. `My Crops / माझी पिके`, `Mandi Prices / बाजारभाव`, `AI Doctor`, `Vyapari Requirements / व्यापारी मागण्या`). Tile/page text must use those labels as-is; this doc governs only their visual styling.
- Brand wordmark `AGROVERCITY` in bold caps; auth tagline `कृषी डिजिटल सेतू`; splash tagline `LEARN • GROW • FEED THE WORLD`.

---

## 4. Component Patterns

- **Headers:** dark/gradient emerald app bar — white logo badge + `AGROVERCITY` + language pill; landing header adds `● Live Data` pulse badge, avatar, notification bell with red badge.
- **Cards:** white, 16–20 px radius, subtle border/shadow, pastel icon square (12 px radius); selected card gets mint fill + green outline.
- **Buttons:** full-width emerald gradient pill with arrow suffix (`→ Secure Login`, `Send OTP →`); destructive = rose text; secondary = outlined.
- **Inputs:** rounded 12–14 px outlined fields, leading icon in pastel circle; WhatsApp field with `+91` prefix; 4-digit MPIN with eye visibility toggle; OTP field with countdown/resend.
- **Bottom sheets:** drag handle, title + close `×`, rounded top corners (All Tools, Profile Switcher, AI Bot, hub pickers).
- **Farmer feature pages:** every farmer-menu tile pushes a dedicated page (`lib/screens/farmer/`) on the shared `FarmerPageScaffold` — emerald-gradient app bar (`#2E7D32 → #388E3C → #43A047`, bottom radius 24) with back button, icon + title/subtitle, header **refresh button** (spins while the page re-fetches live data; on all 16 farmer feature pages), `● Live` badge; body uses pill tab bars, pastel-bordered cards and status chips mirroring the web page's tabs/options.
- **Grids:** 4-column All Tools grid (15 tiles); 3×2 pastel All Services grid on farmer landing.
- **Step flows:** indicator chips (`1. मोबाईल ✓ → 2. MPIN सुरक्षा → 3. खेत व फसल`) reused for registration, lease flow, course builder.
- **Bottom navigation (sculpted):** `Switch Persona` (left) | floating circular green **AI Bot** FAB with sparkles (center notch) | `All Tools` (right).
- **Lists (profile style):** circular avatar with camera/edit badges, persona chip (`Selected Persona: Farmer`), white rows = pastel icon + label + chevron.

---

## 5. Persona Accent Map (profile switcher)

| Persona | Accent / background | Module doc |
| :--- | :--- | :--- |
| Farmer 👨‍🌾 | `#2E7D32` / `#EAF7EE` | `02_farmer_module.md` |
| Transporter 🚛 | `#0288D1` / `#E1F5FE` | `06_transporter_module.md` |
| Women Hub 👩 | `#D81B60` / `#FCE4EC` | `03_woman_hub_module.md` |
| Vyapari 🏪 | `#F57C00` / `#FFF3E0` | `04_agri_market_seller_module.md`, `07_agri_vyapari_module.md` |
| Equipment Owner 🚜 | `#7B1FA2` / `#F3E5F5` | `08_equipment_owner_module.md` |
| Teacher 👨‍🏫 | `#0097A7` / `#E0F7FA` | `10_gurukul_instructor_module.md` |
| Customer 👥 | `#5E35B1` / `#EDE7F6` | `01_ecosystem_hub.md` |
| Nursery 🪴 | `#2E7D32` / `#E8F5E9` | `01_ecosystem_hub.md` (Tree Plantation) |
| Landlord / 7-12 📄 | `#00897B` / `#E0F2F1` | `05_farm_landlord_module.md` |
| Milk Vendor 🥛 | cream/gold + emerald | `09_milk_vendor_module.md` |

Scope note (`mainfeatures.md` §1, §4): the finalized roster is these 9 personas. Nursery and Customer tiles appear in the `profile_switch.png` reference image, and Nursery/Exporter/Direct Buyer/Gaushala/Cold Storage surfaces exist in the web frontend, but they are **not in the finalized scope** — no module docs or accent tokens are maintained for them.

Every persona module keeps the shared emerald brand header; the accent color drives module CTAs, active states, icon squares, and highlight cards.
