// ==========================================================================
// MILK VENDOR — CLIENT HISTORY SHEET (2026-12-19 user request)
// "Client added, then paused — the history must show on the client."
// The server stores the lifecycle on the client object itself (live-probed
// via the admin API): createdAt, status, and pauseRanges
// [{startDate, endDate, reason}] — so the timeline is server-truthful.
// Deactivation has no dedicated timestamp (derived from updatedAt, labelled
// as approximate — docs/gapmodule0.md #41). Activity summaries come from
// GET /deliveries|bills|payments?clientId= (swagger-confirmed filters).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class ClientHistorySheet {
  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> client,
    String lang = 'en',
  }) =>
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _ClientHistorySheet(client: client, lang: lang),
      );
}

class _ClientHistorySheet extends StatefulWidget {
  final Map<String, dynamic> client;
  final String lang;
  const _ClientHistorySheet({required this.client, this.lang = 'en'});

  @override
  State<_ClientHistorySheet> createState() => _ClientHistorySheetState();
}

class _Event {
  final String date; // ISO or formatted
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  const _Event(this.date, this.title, this.subtitle, this.icon, this.color);
}

class _ClientHistorySheetState extends State<_ClientHistorySheet> {
  static const Color _accent = Color(0xFFC68A00);
  static const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  bool _loading = true;
  List<Map<String, dynamic>> _deliveries = [];
  List<Map<String, dynamic>> _bills = [];
  List<Map<String, dynamic>> _payments = [];

  String get _lang => widget.lang;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = strOf(widget.client, ['id', 'clientId']);
    final results = await Future.wait([
      ApiService.getMilkDeliveries(clientId: id),
      ApiService.getMilkBills(clientId: id),
      ApiService.getMilkPayments(clientId: id),
    ]);
    if (!mounted) return;
    setState(() {
      _deliveries = results[0];
      _bills = results[1];
      _payments = results[2];
      _loading = false;
    });
  }

  String _fmt(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso.isEmpty ? '—' : iso;
    return '${d.day.toString().padLeft(2, '0')} ${_monthNames[d.month - 1]} ${d.year}';
  }

  List<_Event> get _events {
    final c = widget.client;
    final events = <_Event>[];
    final created = strOf(c, ['createdAt']);
    if (created.isNotEmpty) {
      events.add(_Event(
        created,
        trLang(_lang, 'Client added', 'ग्राहक जोड़ा गया', 'ग्राहक जोडला'),
        trLang(
          _lang,
          '${strOf(c, ['defaultLiters', 'defaultQuantityLiters'], '?')} L · ${strOf(c, ['scheduleType'], 'daily')} · ${strOf(c, ['defaultShift'], 'morning')} shift',
          '${strOf(c, ['defaultLiters', 'defaultQuantityLiters'], '?')} ली · ${strOf(c, ['scheduleType'], 'daily')} · ${strOf(c, ['defaultShift'], 'morning')} शिफ्ट',
          '${strOf(c, ['defaultLiters', 'defaultQuantityLiters'], '?')} लि · ${strOf(c, ['scheduleType'], 'daily')} · ${strOf(c, ['defaultShift'], 'morning')} शिफ्ट',
        ),
        Icons.person_add_alt_rounded,
        const Color(0xFF047857),
      ));
    }
    final ranges = c['pauseRanges'] is List
        ? (c['pauseRanges'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    ranges.sort((a, b) => strOf(a, ['startDate']).compareTo(strOf(b, ['startDate'])));
    for (final r in ranges) {
      final start = strOf(r, ['startDate']);
      final end = strOf(r, ['endDate']);
      final reason = strOf(r, ['reason']);
      events.add(_Event(
        start,
        trLang(_lang, 'Paused', 'रोका गया', 'थांबवले'),
        reason.isEmpty
            ? trLang(_lang, 'Deliveries paused', 'डिलीवरी रोकी गई', 'डिलिव्हरी थांबवली')
            : '${trLang(_lang, 'Reason', 'कारण', 'कारण')}: $reason',
        Icons.pause_circle_outline_rounded,
        const Color(0xFFB45309),
      ));
      if (end.isNotEmpty) {
        events.add(_Event(
          end,
          trLang(_lang, 'Resumed', 'फिर शुरू', 'पुन्हा सुरू'),
          trLang(_lang, 'Deliveries resumed', 'डिलीवरी फिर शुरू', 'डिलिव्हरी पुन्हा सुरू'),
          Icons.play_circle_outline_rounded,
          const Color(0xFF0369A1),
        ));
      }
    }
    if (strOf(c, ['status']) == 'deactivated') {
      events.add(_Event(
        strOf(c, ['updatedAt'], ''),
        trLang(_lang, 'Deactivated', 'निष्क्रिय किया गया', 'निष्क्रिय केले'),
        trLang(_lang, 'Approximate date — the server stores no deactivation timestamp.',
            'अनुमानित तिथि — सर्वर पर निष्क्रियता का समय नहीं है।', 'अंदाजे तारीख — सर्व्हरवर निष्क्रियतेची वेळ नाही.'),
        Icons.block_rounded,
        Colors.red.shade600,
      ));
    }
    events.sort((a, b) => a.date.compareTo(b.date));
    return events;
  }

  num get _totalLiters => _deliveries.fold<num>(
      0, (s, d) => s + (numOf(d, ['liters']) ?? (numOf(d, ['quantityMilliLitres']) ?? 0) / 1000));

  String get _deliverySpan {
    final dates = _deliveries
        .map((d) => strOf(d, ['date']))
        .where((s) => s.isNotEmpty)
        .toList()
      ..sort();
    if (dates.isEmpty) return '—';
    if (dates.length == 1) return _fmt(dates.first);
    return '${_fmt(dates.first)} → ${_fmt(dates.last)}';
  }

  num _sumRupees(List<Map<String, dynamic>> rows, List<String> keys) =>
      rows.fold<num>(0, (s, r) => s + (numOf(r, keys) ?? 0));

  @override
  Widget build(BuildContext context) {
    final name = strOf(widget.client, ['name'], '—');
    final status = strOf(widget.client, ['status'], 'active');
    final events = _events;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${trLang(_lang, 'Client history', 'ग्राहक इतिहास', 'ग्राहक इतिहास')} — $name',
                      style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                    ),
                  ),
                  farmerStatusChip(
                    status,
                    status == 'active'
                        ? const Color(0xFF047857)
                        : status == 'paused'
                            ? const Color(0xFFB45309)
                            : Colors.red.shade600,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(trLang(_lang, 'TIMELINE', 'टाइमलाइन', 'टाइमलाइन'),
                  style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              const SizedBox(height: 8),
              if (events.isEmpty)
                Text(trLang(_lang, 'No history recorded yet.', 'अभी कोई इतिहास नहीं।', 'अजून इतिहास नाही.'),
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)))
              else
                for (final e in events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: e.color.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(e.icon, size: 14, color: e.color),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.title,
                                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                              if (e.subtitle.isNotEmpty)
                                Text(e.subtitle,
                                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
                              Text(_fmt(e.date),
                                  style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 8),
              Text(trLang(_lang, 'ACTIVITY', 'गतिविधि', 'कृती'),
                  style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              const SizedBox(height: 8),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Center(child: CircularProgressIndicator(color: _accent, strokeWidth: 2)),
                )
              else ...[
                _activityTile(
                  Icons.water_drop_outlined,
                  trLang(_lang, 'Deliveries', 'डिलीवरी', 'डिलिव्हरी'),
                  trLang(_lang, '${_deliveries.length} deliveries · ${_totalLiters.toStringAsFixed(1)} L',
                      '${_deliveries.length} डिलीवरी · ${_totalLiters.toStringAsFixed(1)} ली',
                      '${_deliveries.length} डिलिव्हरी · ${_totalLiters.toStringAsFixed(1)} लि'),
                  _deliverySpan,
                ),
                const SizedBox(height: 6),
                _activityTile(
                  Icons.receipt_long_rounded,
                  trLang(_lang, 'Bills', 'बिल', 'बिल'),
                  trLang(_lang, '${_bills.length} bills · ₹${_sumRupees(_bills, ['amountRupees', 'totalRupees', 'amount']).round()}',
                      '${_bills.length} बिल · ₹${_sumRupees(_bills, ['amountRupees', 'totalRupees', 'amount']).round()}',
                      '${_bills.length} बिल · ₹${_sumRupees(_bills, ['amountRupees', 'totalRupees', 'amount']).round()}'),
                  '',
                ),
                const SizedBox(height: 6),
                _activityTile(
                  Icons.payments_outlined,
                  trLang(_lang, 'Payments received', 'भुगतान मिले', 'देयके मिळाली'),
                  trLang(_lang, '${_payments.length} payments · ₹${_sumRupees(_payments, ['amountRupees', 'amount']).round()}',
                      '${_payments.length} भुगतान · ₹${_sumRupees(_payments, ['amountRupees', 'amount']).round()}',
                      '${_payments.length} देयके · ₹${_sumRupees(_payments, ['amountRupees', 'amount']).round()}'),
                  '',
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _activityTile(IconData icon, String title, String value, String span) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: _accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
                Text(value, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF047857), fontWeight: FontWeight.w700)),
                if (span.isNotEmpty && span != '—')
                  Text(span, style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
