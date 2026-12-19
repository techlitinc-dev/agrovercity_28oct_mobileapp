/// Client-side Indian national calendar (Śaka) helper for the Woman Hub
/// dashboard calendar.
///
/// The backend only supplies today's Śaka date
/// (`GET /v1/women/dashboard` → `calendar: {sakaYear, month, day, label}` —
/// live-verified 2026-12-19; no panchang/tithi/festival endpoint exists).
/// This helper derives the rest of the year from that single anchor:
///
///  - the 12 canonical month names (en + Devanagari, shared hi/mr);
///  - month lengths per the Indian national calendar (Calendar Reform
///    Committee): Vaisakha–Bhadrapada (months 2–6) have 31 days,
///    Ashwin–Phalguna (months 7–12) have 30, and Chaitra has 30 days — 31
///    in a leap Śaka year;
///  - leap years follow the Gregorian rule on `sakaYear + 78`.
///
/// Verified against the live anchor: with this rule Margashirsha 1 of 1948
/// lands on 2026-11-22 and Chaitra 1 on 2026-03-22 — both match the real
/// civil calendar for the current Śaka year.
///
/// Approximation note: only the CURRENT month is anchored to the server's
/// date; neighbouring months use the civil month-length rule, so a month
/// boundary can drift ±1 day from the true (lunisolar) panchang. Tithi /
/// nakshatra / festival data does not exist server-side and is not invented.
library;

class SakaCalendar {
  static const monthsEn = [
    'Chaitra', 'Vaisakha', 'Jyeshtha', 'Ashadha', 'Shravana', 'Bhadrapada',
    'Ashwin', 'Kartik', 'Margashirsha', 'Pausha', 'Magha', 'Phalguna',
  ];
  static const monthsHi = [
    'चैत्र', 'वैशाख', 'ज्येष्ठ', 'आषाढ़', 'श्रावण', 'भाद्रपद',
    'आश्विन', 'कार्तिक', 'मार्गशीर्ष', 'पौष', 'माघ', 'फाल्गुन',
  ];

  /// Server month names can differ in spelling ("Kartik" vs "Kartika") —
  /// match case-insensitively on a prefix of 4+ chars.
  static int monthIndex(String serverMonth) {
    final m = serverMonth.toLowerCase();
    for (var i = 0; i < monthsEn.length; i++) {
      if (monthsEn[i].toLowerCase().startsWith(m) ||
          m.startsWith(monthsEn[i].toLowerCase())) {
        return i;
      }
    }
    return -1;
  }

  static bool isLeapYear(int sakaYear) {
    final g = sakaYear + 78;
    return g % 4 == 0 && (g % 100 != 0 || g % 400 == 0);
  }

  static int monthLength(int monthIndex, int sakaYear) {
    if (monthIndex == 0) return isLeapYear(sakaYear) ? 31 : 30; // Chaitra
    if (monthIndex >= 1 && monthIndex <= 5) return 31; // Vaisakha..Bhadrapada
    return 30; // Ashwin..Phalguna
  }

  /// Gregorian date of `day` (1-based) in [monthIdx] of the anchored Śaka
  /// year. [anchorToday] is the device's current date and must correspond
  /// to [anchorMonthIdx]/[anchorDay] from the server.
  static DateTime dateFor(
    int monthIdx,
    int day,
    int sakaYear, {
    required DateTime anchorToday,
    required int anchorMonthIdx,
    required int anchorDay,
  }) {
    var daysBeforeAnchorMonth = 0;
    for (var i = 0; i < anchorMonthIdx; i++) {
      daysBeforeAnchorMonth += monthLength(i, sakaYear);
    }
    final anchorDayOfYear = daysBeforeAnchorMonth + anchorDay;
    final targetDayOfYear =
        List.generate(monthIdx, (i) => monthLength(i, sakaYear))
                .fold<int>(0, (a, b) => a + b) +
            day;
    return anchorToday
        .add(Duration(days: targetDayOfYear - anchorDayOfYear));
  }

  /// Day-of-week grid (Sunday-first) for one month: index 0..(leadingBlanks
  /// + length - 1), where null entries are leading blanks.
  static List<int?> monthGrid(int monthIdx, int sakaYear,
      {required DateTime anchorToday,
      required int anchorMonthIdx,
      required int anchorDay}) {
    final first = dateFor(monthIdx, 1, sakaYear,
        anchorToday: anchorToday,
        anchorMonthIdx: anchorMonthIdx,
        anchorDay: anchorDay);
    // Dart: Monday=1 .. Sunday=7. Sunday-first grid column = weekday % 7.
    final leading = first.weekday % 7;
    final len = monthLength(monthIdx, sakaYear);
    return [
      for (var i = 0; i < leading; i++) null,
      for (var d = 1; d <= len; d++) d,
    ];
  }
}
