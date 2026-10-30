import 'package:flutter/material.dart';

class AppColors {
  // Brand Greens
  static const Color primaryGreen = Color(0xFF1E7B44);
  static const Color primaryDarkGreen = Color(0xFF14532D);
  static const Color primaryLightGreen = Color(0xFFE8F5E9);
  static const Color iconBgGreen = Color(0xFFEAF7EE);
  static const Color accentGreen = Color(0xFF22C55E);

  // Backgrounds
  static const Color screenBackground = Color(0xFFF3F7F4);
  static const Color cardBackground = Colors.white;

  // Borders & Dividers
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color borderGreen = Color(0xFF1E7B44);
  static const Color dividerColor = Color(0xFFF1F5F9);

  // Text Colors
  static const Color textDark = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textPlaceholder = Color(0xFF94A3B8);
  static const Color textBrandGreen = Color(0xFF14532D);
  static const Color textTaglineGreen = Color(0xFF1E7B44);

  // Status & Alerts
  static const Color errorRed = Color(0xFFDC2626);
  static const Color successGreen = Color(0xFF16A34A);

  // Button Gradient
  static const LinearGradient buttonGradient = LinearGradient(
    colors: [
      Color(0xFF22864C),
      Color(0xFF166534),
    ],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // Emerald Accents (#2E7D32 - Agrovercity Farmer Theme)
  static const Color emeraldGreen = Color(0xFF2E7D32);
  static const Color emeraldDark = Color(0xFF1B5E20);
  static const Color emeraldLight = Color(0xFFE8F5E9);
  static const Color emeraldBorder = Color(0xFFA5D6A7);
  static const Color emeraldSurface = Color(0xFFF4F9F5);

  // Emerald Button Gradient
  static const LinearGradient emeraldButtonGradient = LinearGradient(
    colors: [
      Color(0xFF2E7D32),
      Color(0xFF1B5E20),
    ],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // Farmer Landing Page Header Gradient (Lush Emerald to Forest Green)
  static const LinearGradient farmerHeaderGradient = LinearGradient(
    colors: [
      Color(0xFF2E7D32),
      Color(0xFF388E3C),
      Color(0xFF43A047),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // 6 Services Pastel Card Colors (from farmer persona reference)
  static const Color cardCropHealth = Color(0xFFEBF7EE);
  static const Color cardMarketPrices = Color(0xFFFFF3E3);
  static const Color cardWeatherAdvisory = Color(0xFFEBF5FE);
  static const Color cardSoilTesting = Color(0xFFF8EFEA);
  static const Color cardAgriLoans = Color(0xFFFFFCE6);
  static const Color cardGovtSchemes = Color(0xFFFCEEEF);

  // Custom Bottom Navigation Bar
  static const Color navBarBackground = Color(0xFFEFF2EB);
  static const Color navBarBorder = Color(0xFFE1E5DC);
  static const Color navBarActive = Color(0xFF2E7D32);
  static const Color navBarInactive = Color(0xFF4A5568);
}
