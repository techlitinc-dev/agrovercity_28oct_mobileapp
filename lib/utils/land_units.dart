/// Land-area units for farmer profiles.
///
/// The server stores everything as acres (`landAreaAcres` / `farmSizeAcres`)
/// — Swagger has no unit field — so the user's unit choice is a
/// client-side presentation concern: values are converted to acres before
/// every API call and converted back for display/entry.
///
/// Conversion factors (Maharashtra-biased, matching the app's en/hi/mr
/// language support):
///   1 Acre  = 40 Guntha
///   1 Bigha = 0.625 Acre (27,000 sq ft)
library;

enum LandUnit { acre, guntha, bigha }

/// Parses a stored [LandUnit.key], defaulting to acres.
LandUnit landUnitFromKey(String? key) => LandUnit.values.firstWhere(
      (u) => u.key == key,
      orElse: () => LandUnit.acre,
    );

extension LandUnitX on LandUnit {
  /// Acres per one of this unit.
  double get acresPerUnit {
    switch (this) {
      case LandUnit.acre:
        return 1;
      case LandUnit.guntha:
        return 1 / 40;
      case LandUnit.bigha:
        return 0.625;
    }
  }

  /// Convert a user-entered value in this unit to acres (for the API).
  double toAcres(double value) => value * acresPerUnit;

  /// Convert stored acres into this unit (for display/entry).
  double fromAcres(double acres) => acres / acresPerUnit;

  /// Stable key for local persistence (SharedPreferences).
  String get key => name;

  /// Display label in the app's selected language (en/hi/mr; anything else
  /// falls back to English). Unit names are transliterated proper nouns.
  String labelFor(String lang) {
    switch (this) {
      case LandUnit.acre:
        return lang == 'hi' ? 'एकड़' : lang == 'mr' ? 'एकर' : 'Acres';
      case LandUnit.guntha:
        return lang == 'hi' || lang == 'mr' ? 'गुंठा' : 'Guntha';
      case LandUnit.bigha:
        return lang == 'hi' || lang == 'mr' ? 'बीघा' : 'Bigha';
    }
  }
}

/// Formats a unit value for display/entry, trimming trailing zeros
/// (80.0 → '80', 0.05 → '0.05').
String formatLandValue(double value) {
  final s = value.toStringAsFixed(2);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}
