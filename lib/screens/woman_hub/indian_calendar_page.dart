// ==========================================================================
// WOMAN HUB (docs/03) — Indian Calendar detail + full-year view
// 2026-12-19 (user decision): the dashboard's Indian-calendar card is now
// tappable and opens this page — today's full details plus the full Śaka
// year as 12 month grids. The backend only provides today's Śaka date
// (GET /v1/women/dashboard → calendar {sakaYear, month, day, label}); the
// rest of the year is derived client-side (lib/utils/saka_calendar.dart).
// Tithi/nakshatra/festival data does not exist server-side and is not
// invented — the view shows the Śaka ↔ Gregorian dual dates.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/saka_calendar.dart';
import '../farmer/farmer_page_common.dart';

class IndianCalendarPage extends StatelessWidget {
  final Map<String, dynamic> calendar;
  final String lang;
  const IndianCalendarPage({super.key, required this.calendar, this.lang = 'en'});

  @override
  Widget build(BuildContext context) {
    final sakaYear = calendar['sakaYear'] is num
        ? (calendar['sakaYear'] as num).toInt()
        : DateTime.now().year - 78;
    final label = strOf(calendar, ['label'], '—');
    final monthName = strOf(calendar, ['month']);
    final day = calendar['day'] is num ? (calendar['day'] as num).toInt() : 0;
    final anchorIdx = SakaCalendar.monthIndex(monthName);
    final today = DateTime.now();

    final weekdays = lang == 'hi'
        ? const ['रवि', 'सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि']
        : lang == 'mr'
            ? const ['रवि', 'सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि']
            : const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    final todayGreg = anchorIdx >= 0
        ? SakaCalendar.dateFor(anchorIdx, day <= 0 ? 1 : day, sakaYear,
            anchorToday: today, anchorMonthIdx: anchorIdx, anchorDay: day <= 0 ? 1 : day)
        : today;
    final weekdayName = weekdays[todayGreg.weekday % 7];
    final leap = SakaCalendar.isLeapYear(sakaYear);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const BackButton(color: Color(0xFF0F172A)),
        title: Text(trLang(lang, 'Indian Calendar', 'भारतीय कैलेंडर', 'भारतीय कॅलेंडर'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // ---- Today: full details ----
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF065F46), Color(0xFF134E4A)]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trLang(lang, 'TODAY', 'आज', 'आज'),
                    style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFFA7F3D0))),
                const SizedBox(height: 4),
                Text(label,
                    style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(height: 6),
                Text(
                  '$weekdayName, ${todayGreg.day.toString().padLeft(2, '0')}-${todayGreg.month.toString().padLeft(2, '0')}-${todayGreg.year}',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFFA7F3D0)),
                ),
                const SizedBox(height: 4),
                Text(
                  trLang(lang,
                      'Śaka year $sakaYear · ${leap ? 'leap year (Chaitra 31 days)' : 'normal year (Chaitra 30 days)'}',
                      'शक वर्ष $sakaYear · ${leap ? 'अधिवर्ष (चैत्र 31 दिन)' : 'सामान्य वर्ष (चैत्र 30 दिन)'}',
                      'शक वर्ष $sakaYear · ${leap ? 'अधिकवर्ष (चैत्र ३१ दिवस)' : 'सामान्य वर्ष (चैत्र ३० दिवस)'}'),
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF6EE7B7)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(trLang(lang, 'Full year — Śaka $sakaYear', 'पूरा वर्ष — शक $sakaYear', 'संपूर्ण वर्ष — शक $sakaYear'),
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
          const SizedBox(height: 8),
          if (anchorIdx < 0)
            farmerEmptyState(
              Icons.calendar_month_outlined,
              trLang(lang, 'Calendar unavailable', 'कैलेंडर उपलब्ध नहीं', 'कॅलेंडर उपलब्ध नाही'),
              trLang(lang, 'The server did not send a recognisable month.', 'सर्वर ने पहचानने योग्य माह नहीं भेजा।', 'सर्व्हरने ओळखण्यायोग्य महिना पाठवला नाही.'),
              const Color(0xFFB45309),
            )
          else
            ...List<Widget>.generate(
                12, (m) => _monthCard(context, m, sakaYear, anchorIdx, day, today, weekdays)),
        ],
        ),
    );
  }

  Widget _monthCard(BuildContext context, int m, int sakaYear, int anchorIdx,
      int anchorDay, DateTime today, List<String> weekdays) {
    final cells = SakaCalendar.monthGrid(m, sakaYear,
        anchorToday: today, anchorMonthIdx: anchorIdx, anchorDay: anchorDay);
    final nameEn = SakaCalendar.monthsEn[m];
    final nameHi = SakaCalendar.monthsHi[m];
    final isCurrentMonth = m == anchorIdx;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: isCurrentMonth ? const Color(0xFF10B981) : const Color(0xFFF1F5F9)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lang == 'en' ? '$nameEn · Śaka $sakaYear' : '$nameHi · शक $sakaYear',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ),
              if (isCurrentMonth)
                farmerStatusChip(trLang(lang, 'This month', 'यह माह', 'हा महिना'), const Color(0xFF059669)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final w in weekdays)
                Expanded(
                  child: Center(
                    child: Text(w,
                        style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var row = 0; row * 7 < cells.length; row++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(
                      child: _dayCell(
                        context,
                        row * 7 + c < cells.length ? cells[row * 7 + c] : null,
                        m, sakaYear, anchorIdx, anchorDay, today,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _dayCell(BuildContext context, int? day, int monthIdx, int sakaYear,
      int anchorIdx, int anchorDay, DateTime today) {
    if (day == null) return const SizedBox(height: 26);
    final isToday = monthIdx == anchorIdx && day == anchorDay;
    final greg = SakaCalendar.dateFor(monthIdx, day, sakaYear,
        anchorToday: today, anchorMonthIdx: anchorIdx, anchorDay: anchorDay);
    return GestureDetector(
      onTap: () => showModalBottomSheet(
        context: context,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44, height: 5,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '$day ${lang == 'en' ? SakaCalendar.monthsEn[monthIdx] : SakaCalendar.monthsHi[monthIdx]}, $sakaYear Śaka',
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 4),
                Text(
                  '${greg.day.toString().padLeft(2, '0')}-${greg.month.toString().padLeft(2, '0')}-${greg.year} · ${isToday ? trLang(lang, 'Today', 'आज', 'आज') : ''}',
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ),
      ),
      child: Container(
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isToday ? const Color(0xFF059669) : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Text(
          '$day',
          style: GoogleFonts.inter(
            fontSize: 9.5,
            fontWeight: isToday ? FontWeight.w900 : FontWeight.w500,
            color: isToday ? Colors.white : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }
}
