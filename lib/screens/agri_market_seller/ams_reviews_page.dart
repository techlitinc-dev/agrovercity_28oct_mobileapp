// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Reviews (routed extra)
// Web parity: /agriMarketSeller/reviews (ReviewsView.tsx) — verified-purchase
// reviews + "Respond to review" (held subject to moderation).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsReviewsPage extends StatefulWidget {
  final String lang;
  const AmsReviewsPage({super.key, this.lang = 'en'});

  @override
  State<AmsReviewsPage> createState() => _AmsReviewsPageState();
}

class _AmsReviewsPageState extends State<AmsReviewsPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  List<Map<String, dynamic>> _reviews = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getAmsReviews();
    if (!mounted) return;
    setState(() {
      _reviews = rows;
      _loading = false;
    });
  }

  Widget _stars(num value) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          5,
          (i) => Icon(i < value.round() ? Icons.star_rounded : Icons.star_border_rounded,
              size: 13, color: const Color(0xFFF59E0B)),
        ),
      );

  Future<void> _respond(Map<String, dynamic> r) async {
    final id = strOf(r, ['id', 'ratingId', '_id']);
    final ctrl = TextEditingController();
    var busy = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Respond to review', 'समीक्षा का जवाब', 'आढाव्याला उत्तर'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: ctrl,
                maxLines: 3,
                onChanged: (_) => setDlg(() {}),
                decoration: farmerInputDeco(trLang(widget.lang, 'Your public response…', 'आपका सार्वजनिक जवाब…', 'तुमचे सार्वजनिक उत्तर…')),
              ),
              const SizedBox(height: 6),
              Text(
                trLang(
                  widget.lang,
                  'Your public response — held subject to moderation before display.',
                  'आपका सार्वजनिक जवाब — प्रदर्शन से पहले मॉडरेशन में रहेगा।',
                  'तुमचे सार्वजनिक उत्तर — प्रदर्शनापूर्वी मॉडरेशनमध्ये राहील.',
                ),
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: (busy || ctrl.text.trim().isEmpty)
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.respondAmsReview(id, ctrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Response submitted for moderation.', 'जवाब मॉडरेशन के लिए सबमिट हुआ।', 'उत्तर मॉडरेशनसाठी सबमिट झाले.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Submit', 'सबमिट करें', 'सबमिट करा')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Reviews', 'समीक्षाएं', 'आढावे'),
      subtitle: trLang(
        widget.lang,
        'Verified-purchase reviews on your products',
        'आपके प्रोडक्ट पर सत्यापित-खरीद समीक्षाएं',
        'तुमच्या प्रोडक्टवरील सत्यापित-खरेदी आढावे',
      ),
      icon: Icons.star_outline_rounded,
      iconColor: const Color(0xFFF59E0B),
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : _reviews.isEmpty
              ? farmerEmptyState(
                  Icons.star_outline_rounded,
                  trLang(widget.lang, 'No verified-purchase reviews yet.', 'अभी कोई सत्यापित-खरीद समीक्षा नहीं।', 'अजून सत्यापित-खरेदी आढावे नाहीत.'),
                  trLang(
                    widget.lang,
                    'Reviews appear here after buyers rate delivered orders.',
                    'खरीदारों के डिलीवर ऑर्डर रेट करने पर समीक्षाएं यहां दिखेंगी।',
                    'खरेदीदार डिलिव्हर्ड ऑर्डर रेट केल्यावर आढावे येथे दिसतील.',
                  ),
                  _accent,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _reviews.map((r) {
                    final reply = strOf(r, ['response', 'reply']);
                    return farmerCard(
                      borderColor: const Color(0xFFFED7AA),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(strOf(r, ['productTitle', 'product', 'raterName'],
                                        trLang(widget.lang, 'Review', 'समीक्षा', 'आढावा')),
                                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                              ),
                              _stars(r['stars'] is num ? r['stars'] as num : (r['rating'] is num ? r['rating'] as num : 0)),
                            ],
                          ),
                          if (strOf(r, ['comment']).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(strOf(r, ['comment']),
                                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569))),
                            ),
                          Text(
                            strOf(r, ['createdAt']).split('T').first,
                            style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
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
                                  Text(trLang(widget.lang, 'YOUR RESPONSE', 'आपका जवाब', 'तुमचे उत्तर'),
                                      style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF0369A1))),
                                  Text(reply, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF475569))),
                                ],
                              ),
                            )
                          else
                            OutlinedButton.icon(
                              onPressed: () => _respond(r),
                              icon: const Icon(Icons.reply_rounded, size: 13),
                              label: Text(trLang(widget.lang, 'Respond to review', 'समीक्षा का जवाब दें', 'आढाव्याला उत्तर द्या')),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF475569),
                                side: const BorderSide(color: Color(0xFFE2E8F0)),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                              ),
                            ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
    );
  }
}
