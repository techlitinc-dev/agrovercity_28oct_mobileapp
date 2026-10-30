# AGROVERCITY Mobile Application (Flutter)

A Flutter mobile application recreating the Agrovercity Login & Authentication interface, integrated with the live Swagger API endpoints at `http://65.20.92.22:8000`.

---

## 📱 Features

- **Pixel-Accurate UI**: Faithfully replicates the Agrovercity design from `images_reference/6273769698797229206.jpg`.
  - Brand Header with official logo and "कृषि डिजिटल सेतु" tagline.
  - Multi-language switcher pill (मराठी, हिन्दी, English).
  - Elevated card with Login and Registration tabs.
  - WhatsApp mobile number input with `+91` country code.
  - 4-digit MPIN with obscure toggle.
  - "MPIN Forget? ->" OTP flow.
  - "Secure Login" button with loading indicator.
- **Backend API Integration (`http://65.20.92.22:8000`)**:
  - `POST /v1/auth/login`: Authenticate with phone & 4-digit MPIN.
  - `POST /v1/auth/check`: Pre-validate phone registration status.
  - `POST /v1/auth/otp/send`: Request OTP for verification / MPIN reset.
  - `POST /v1/auth/otp/verify`: Verify received OTP.
  - `POST /v1/auth/mpin/reset`: Reset 4-digit MPIN.
  - `POST /v1/auth/register`: Farmer onboarding registration.
- **Session Management**:
  - Persists JWT `accessToken` & `refreshToken` in `SharedPreferences`.
  - Auto-navigation to `HomeScreen` dashboard when authenticated.

---

## 🚀 How to Run

### 1. Web / Chrome Preview:
```bash
flutter run -d chrome
```
Or view the pre-built release bundle:
```bash
python3 -m http.server 8085 --directory build/web
# Open in browser: http://localhost:8085
```

### 2. Android Device / Emulator:
```bash
flutter run -d android
```

### 3. Run Automated Tests:
```bash
flutter test
```
