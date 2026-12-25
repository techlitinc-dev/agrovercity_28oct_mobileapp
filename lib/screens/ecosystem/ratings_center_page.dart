// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Ratings & Reviews
// Web parity: /ratings (RatingsCenterPage.tsx) — tabs Pending (N) /
// Received (N) / Given by me (N), average + trust tier, reply flow,
// Rate-now modal for pending prompts.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class RatingsCenterPage extends StatefulWidget {
  final String lang;
  const RatingsCenterPage({super.key, this.lang = 'en'});

  @override
  State<RatingsCenterPage> createState() => _RatingsCenterPageState();
}

class _RatingsCenterPageState extends State<RatingsCenterPage> {
  static const Color _accent = Color(0xFF059669);

  // Web PROMPT_TO_BOOKING_KIND (RatingsCenterPage.tsx) — extended
  // 2026-12-25: transport_shipper (the carrying party's prompt) rates the
  // same 'transport' booking kind, and land_lease rides 'lead_connection'
  // (the live RatingIn enum has no 'land_lease' — same contract the land
  // connection dialogs use). dairy_collection / contract_delivery stay
  // unrouted ("rate from the relevant module").
  static const Map<String, String> _promptToBookingKind = {
    'transport_delivery': 'transport',
    'transport_shipper': 'transport',
    'equipment_booking': 'equipment',
    'course_enrollment': 'course_enrollment',
    'marketplace_order': 'marketplace_order',
    'lot_sale': 'lot_sale',
    'lot_purchase': 'lot_purchase',
    'land_lease': 'lead_connection',
  };

  int _tab = 0; // pending / received / given
  bool _loading = true;
  List<Map<String, dynamic>> _pending = [];
  List<Map<String, dynamic>> _received = [];
  List<Map<String, dynamic>> _given = [];
  num? _average;
  int _count = 0;
  String _trustTier = '';

  String _kindLabel(String kind) => switch (kind) {
        'transport_delivery' => trLang(widget.lang, 'Transport delivery', 'ट्रांसपोर्ट डिलीवरी', 'ट्रान्सपोर्ट डिलिव्हरी'),
        'transport_shipper' => trLang(widget.lang, 'Transport trip (you carried)', 'ट्रांसपोर्ट ट्रिप (आपने ढोया)', 'ट्रान्सपोर्ट ट्रिप (तुम्ही नेली)'),
        'equipment_booking' => trLang(widget.lang, 'Equipment rental', 'उपकरण किराया', 'यंत्र भाडे'),
        'course_enrollment' => trLang(widget.lang, 'Course / training', 'कोर्स / प्रशिक्षण', 'कोर्स / प्रशिक्षण'),
        'marketplace_order' => trLang(widget.lang, 'Marketplace order', 'मार्केटप्लेस ऑर्डर', 'मार्केटप्लेस ऑर्डर'),
        'lot_sale' => trLang(widget.lang, 'Produce lot sale', 'उत्पाद लॉट बिक्री', 'उत्पादन लॉट विक्री'),
        'lot_purchase' => trLang(widget.lang, 'Produce lot purchase', 'उत्पाद लॉट खरीद', 'उत्पादन लॉट खरेदी'),
        'land_lease' => trLang(widget.lang, 'Land lease', 'ज़मीन लीज़', 'जमीन लीज'),
        'dairy_collection' => trLang(widget.lang, 'Dairy collection', 'डेयरी संकलन', 'डेअरी संकलन'),
        'contract_delivery' => trLang(widget.lang, 'Contract delivery', 'कॉन्ट्रैक्ट डिलीवरी', 'करार डिलिव्हरी'),
        'transport' => trLang(widget.lang, 'Transport delivery', 'ट्रांसपोर्ट डिलीवरी', 'ट्रान्सपोर्ट डिलिव्हरी'),
        'equipment' => trLang(widget.lang, 'Equipment rental', 'उपकरण किराया', 'यंत्र भाडे'),
        _ => kind.isEmpty ? trLang(widget.lang, 'Transaction', 'लेन-देन', 'व्यवहार') : kind,
      };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getPendingRatings(),
      ApiService.getRatingsMineRaw(),
      ApiService.getRatingsGivenRaw(),
    ]);
    if (!mounted) return;
    final mine = results[1] as Map<String, dynamic>;
    setState(() {
      _pending = results[0] as List<Map<String, dynamic>>;
      _received = mine['recent'] is List
          ? List<Map<String, dynamic>>.from((mine['recent'] as List).whereType<Map>())
          : [];
      _average = mine['average'] is num ? mine['average'] as num : null;
      _count = mine['count'] is num ? (mine['count'] as num).toInt() : _received.length;
      _trustTier = strOf(mine, ['trustTier']);
      _given = results[2] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      '${trLang(widget.lang, 'Pending', 'लंबित', 'प्रलंबित')} (${_pending.length})',
      '${trLang(widget.lang, 'Received', 'प्राप्त', 'प्राप्त')} ($_count)',
      '${trLang(widget.lang, 'Given by me', 'मेरी दी हुई', 'मी दिलेली')} (${_given.length})',
    ];
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Ratings & Reviews', 'रेटिंग और समीक्षाएं', 'रेटिंग व आढावे'),
      subtitle: trLang(
        widget.lang,
        'Rate completed transactions & reply to your reviews',
        'पूर्ण लेन-देन को रेट करें और अपनी समीक्षाओं का जवाब दें',
        'पूर्ण झालेल्या व्यवहारांना रेट द्या व तुमच्या आढाव्यांना उत्तर द्या',
      ),
      icon: Icons.workspace_premium_rounded,
      iconColor: const Color(0xFFF59E0B),
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading ratings…', 'रेटिंग लोड हो रही है…', 'रेटिंग लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                farmerTabPills(tabs: tabs, selected: _tab, color: _accent, onTap: (i) => setState(() => _tab = i)),
                const SizedBox(height: 12),
                if (_tab == 0) _pendingTab(),
                if (_tab == 1) _receivedTab(),
                if (_tab == 2) _givenTab(),
              ],
            ),
    );
  }

  Widget _stars(num value, {double size = 14}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (i) => Icon(
          i < value.round() ? Icons.star_rounded : Icons.star_border_rounded,
          size: size,
          color: const Color(0xFFF59E0B),
        ),
      ),
    );
  }

  Widget _dashedEmpty(String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(title,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
          const SizedBox(height: 4),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
        ],
      ),
    );
  }

  // ------------------------------ Pending ----------------------------------

  Widget _pendingTab() {
    if (_pending.isEmpty) {
      return _dashedEmpty(
        trLang(widget.lang, 'Nothing waiting for your rating', 'रेटिंग की प्रतीक्षा में कुछ नहीं', 'तुमच्या रेटिंगची वाट पाहणारे काही नाही'),
        trLang(
          widget.lang,
          'When a delivery, rental, course or order completes, a rate prompt appears here.',
          'जब डिलीवरी, किराया, कोर्स या ऑर्डर पूरा होगा, रेटिंग प्रॉम्प्ट यहां दिखेगा।',
          'डिलिव्हरी, भाडे, कोर्स किंवा ऑर्डर पूर्ण झाल्यावर रेटिंग प्रॉम्प्ट येथे दिसेल.',
        ),
      );
    }
    return Column(
      children: _pending.map((p) {
        final kind = strOf(p, ['kind']);
        final rateable = _promptToBookingKind.containsKey(kind);
        return farmerCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_kindLabel(kind),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                    Text(
                      'Ref ${strOf(p, ['transactionId', 'id'])}${strOf(p, ['createdAt']).isNotEmpty ? ' · ${strOf(p, ['createdAt']).split('T').first}' : ''}',
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
              if (rateable)
                ElevatedButton(
                  onPressed: () => _openRateModal(p),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                  child: Text(trLang(widget.lang, 'Rate now', 'अभी रेट करें', 'आता रेट द्या')),
                )
              else
                Text(
                  trLang(widget.lang, 'Rate from the relevant module', 'संबंधित मॉड्यूल से रेट करें', 'संबंधित मॉड्यूलमधून रेट द्या'),
                  style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8)),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  void _openRateModal(Map<String, dynamic> p) {
    final kind = strOf(p, ['kind']);
    final bookingKind = _promptToBookingKind[kind]!;
    var stars = 5;
    final reviewCtrl = TextEditingController();
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            '${trLang(widget.lang, 'Rate this', 'रेट करें', 'रेट द्या')} ${_kindLabel(kind).toLowerCase()}',
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ref ${strOf(p, ['transactionId', 'id'])} — ${trLang(widget.lang, 'one rating per transaction', 'प्रति लेन-देन एक रेटिंग', 'प्रति व्यवहार एक रेटिंग')}',
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    onPressed: () => setDlg(() => stars = i + 1),
                    icon: Icon(
                      i < stars ? Icons.star_rounded : Icons.star_border_rounded,
                      color: const Color(0xFFF59E0B),
                      size: 30,
                    ),
                  ),
                ),
              ),
              TextField(
                controller: reviewCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                    trLang(widget.lang, 'Review (optional)', 'समीक्षा (वैकल्पिक)', 'आढावा (ऐच्छिक)')),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.submitRating(
                          bookingKind: bookingKind,
                          bookingId: strOf(p, ['transactionId', 'id']),
                          stars: stars,
                          comment: reviewCtrl.text.trim(),
                          targetRole: null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(
                              widget.lang,
                              'Rating submitted — thank you for keeping the network honest.',
                              'रेटिंग सबमिट हुई — नेटवर्क को भरोसेमंद रखने के लिए धन्यवाद।',
                              'रेटिंग सबमिट झाली — नेटवर्क विश्वासार्ह ठेवल्याबद्दल धन्यवाद.',
                            ),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(busy
                  ? trLang(widget.lang, 'Submitting…', 'सबमिट हो रहा है…', 'सबमिट होत आहे…')
                  : trLang(widget.lang, 'Submit Rating', 'रेटिंग सबमिट करें', 'रेटिंग सबमिट करा')),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------ Received ---------------------------------

  Widget _receivedTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        farmerCard(
          child: Row(
            children: [
              Column(
                children: [
                  Text(
                    _average != null ? _average!.toStringAsFixed(1) : '—',
                    style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
                  ),
                  _stars(_average ?? 0),
                ],
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(
                          text: '$_count',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w900, fontSize: 12, color: const Color(0xFF1E293B))),
                      TextSpan(
                          text: ' ${trLang(widget.lang, 'reviews received', 'समीक्षाएं प्राप्त', 'आढावे प्राप्त')}',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
                    ])),
                    if (_trustTier.isNotEmpty)
                      Text.rich(TextSpan(children: [
                        TextSpan(
                            text: '${trLang(widget.lang, 'Trust tier', 'ट्रस्ट टियर', 'ट्रस्ट टियर')}: ',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
                        TextSpan(
                            text: _trustTier,
                            style: GoogleFonts.inter(
                                fontWeight: FontWeight.w800, fontSize: 11, color: const Color(0xFF047857))),
                      ])),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_received.isEmpty)
          _dashedEmpty(
            trLang(widget.lang, 'No reviews received yet', 'अभी कोई समीक्षा नहीं मिली', 'अजून कोणतेही आढावे प्राप्त झाले नाहीत'),
            trLang(
              widget.lang,
              'Complete bookings and ask your counterparty to rate you.',
              'बुकिंग पूरी करें और सामने वाले पक्ष से रेटिंग दिलवाएं।',
              'बुकिंग पूर्ण करा व समोरच्या पक्षाकडून रेटिंग द्यावी.',
            ),
          )
        else
          ..._received.map(_receivedCard),
      ],
    );
  }

  Widget _receivedCard(Map<String, dynamic> r) {
    final id = strOf(r, ['id', '_id']);
    final tags = r['tags'] is List ? (r['tags'] as List).map((e) => '$e').toList() : <String>[];
    final reply = strOf(r, ['reply']);
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(strOf(r, ['raterName'], trLang(widget.lang, 'Anonymous', 'गुमनाम', 'अनामिक')),
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
              ),
              _stars(r['rating'] is num ? r['rating'] as num : 0),
            ],
          ),
          if (strOf(r, ['comment']).isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(strOf(r, ['comment']),
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 5),
            Wrap(
              spacing: 4,
              children: tags
                  .map((t) => farmerStatusChip(t.replaceAll('_', ' '), const Color(0xFF64748B)))
                  .toList(),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            '${_kindLabel(strOf(r, ['kind']))}${strOf(r, ['createdAt']).isNotEmpty ? ' • ${strOf(r, ['createdAt']).split('T').first}' : ''}',
            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 6),
          if (reply.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FF),
                border: Border.all(color: const Color(0xFFE0F2FE)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trLang(widget.lang, 'YOUR REPLY', 'आपका जवाब', 'तुमचे उत्तर'),
                      style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF0369A1))),
                  Text(reply, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569))),
                ],
              ),
            )
          else
            OutlinedButton.icon(
              onPressed: () => _openReplyDialog(id),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 12),
              label: Text(trLang(widget.lang, 'Reply', 'जवाब दें', 'उत्तर द्या')),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF0369A1),
                side: const BorderSide(color: Color(0xFFBAE6FD)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
        ],
      ),
    );
  }

  void _openReplyDialog(String ratingId) {
    final ctrl = TextEditingController();
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Reply to review', 'समीक्षा का जवाब', 'आढाव्याला उत्तर'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            maxLength: 500,
            onChanged: (_) => setDlg(() {}),
            decoration: farmerInputDeco(trLang(widget.lang, 'Write a short, polite reply…',
                'छोटा, विनम्र जवाब लिखें…', 'थोडके, विनम्र उत्तर लिहा…')),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || ctrl.text.trim().isEmpty)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.replyToRating(ratingId, ctrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                              context,
                              trLang(widget.lang, 'Reply posted on the review.', 'समीक्षा पर जवाब पोस्ट हुआ।', 'आढाव्यावर उत्तर पोस्ट झाले.'),
                              _accent);
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              icon: const Icon(Icons.send_rounded, size: 13),
              label: Text(busy
                  ? trLang(widget.lang, 'Posting…', 'पोस्ट हो रहा है…', 'पोस्ट होत आहे…')
                  : trLang(widget.lang, 'Post reply', 'जवाब पोस्ट करें', 'उत्तर पोस्ट करा')),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------- Given ----------------------------------

  Widget _givenTab() {
    if (_given.isEmpty) {
      return _dashedEmpty(
        trLang(widget.lang, 'You have not rated anyone yet', 'आपने अभी किसी को रेट नहीं किया', 'तुम्ही अजून कोणालाही रेट दिलेले नाही'),
        trLang(
          widget.lang,
          'Open the Pending tab after a completed booking to leave your first rating.',
          'पूरी बुकिंग के बाद Pending टैब खोलें और अपनी पहली रेटिंग दें।',
          'पूर्ण बुकिंगनंतर Pending टॅब उघडा व पहिली रेटिंग द्या.',
        ),
      );
    }
    return Column(
      children: _given.map((r) {
        final tags = r['tags'] is List ? (r['tags'] as List).map((e) => '$e').toList() : <String>[];
        final reply = strOf(r, ['reply']);
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(_kindLabel(strOf(r, ['bookingKind', 'kind'])),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                  ),
                  _stars(r['stars'] is num ? r['stars'] as num : 0),
                ],
              ),
              if (strOf(r, ['comment']).isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(strOf(r, ['comment']),
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
              ],
              if (tags.isNotEmpty) ...[
                const SizedBox(height: 5),
                Wrap(
                  spacing: 4,
                  children: tags
                      .map((t) => farmerStatusChip(t.replaceAll('_', ' '), const Color(0xFF64748B)))
                      .toList(),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                'Ref ${strOf(r, ['bookingId', 'id'])}${strOf(r, ['createdAt']).isNotEmpty ? ' • ${strOf(r, ['createdAt']).split('T').first}' : ''}',
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
              if (reply.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F9FF),
                    border: Border.all(color: const Color(0xFFE0F2FE)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(trLang(widget.lang, 'SELLER REPLIED', 'विक्रेता ने जवाब दिया', 'विक्रेत्याने उत्तर दिले'),
                          style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF0369A1))),
                      Text(reply, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569))),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }
}
