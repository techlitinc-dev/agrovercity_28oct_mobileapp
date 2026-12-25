// ==========================================================================
// SHARED RATING DIALOG — the one 5-star + review composer used by every
// "Rate …" entry point (transport trips, lot deals, equipment jobs, land
// connections, courses). The caller supplies the submit future so each flow
// keeps its own endpoint/contract; server refusals surface verbatim.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../screens/farmer/farmer_page_common.dart';
import '../services/api_service.dart';

/// Shows the star picker + optional review box. [onSubmit] performs the
/// actual POST; return true when a rating was created.
Future<bool> showRatingDialog(
  BuildContext context, {
  required String lang,
  required String title,
  String subtitle = '',
  String reviewLabel = '',
  required Future<void> Function(int stars, String comment) onSubmit,
}) async {
  var stars = 5;
  final reviewCtrl = TextEditingController();
  var busy = false;
  String? error;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (subtitle.isNotEmpty) ...[
                Text(subtitle, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
                const SizedBox(height: 10),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    onPressed: busy ? null : () => setDlg(() => stars = i + 1),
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
                maxLength: 500,
                enabled: !busy,
                decoration: farmerInputDeco(reviewLabel.isEmpty
                    ? trLang(lang, 'Review (optional)', 'समीक्षा (वैकल्पिक)', 'आढावा (ऐच्छिक)')
                    : reviewLabel),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: GoogleFonts.inter(fontSize: 11, color: Colors.red.shade700)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx, false),
              child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.white),
            onPressed: busy
                ? null
                : () async {
                    setDlg(() {
                      busy = true;
                      error = null;
                    });
                    try {
                      await onSubmit(stars, reviewCtrl.text.trim());
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } on ApiException catch (e) {
                      setDlg(() {
                        busy = false;
                        // The generic /v1/ratings endpoint only accepts
                        // transactions the server opened a prompt for —
                        // translate that verdict into actionable words.
                        error = e.code == 'PROMPT_NOT_FOUND'
                            ? trLang(
                                lang,
                                'This deal is not open for rating yet — it appears under Ratings & Reviews → Pending once it is.',
                                'यह सौदा अभी रेटिंग के लिए खुला नहीं है — तैयार होते ही यह रेटिंग और समीक्षा → लंबित में दिखेगा।',
                                'हा करार अजून रेटिंगसाठी खुला नाही — तयार झाल्यावर तो रेटिंग व आढावे → प्रलंबित मध्ये दिसेल.',
                              )
                            : e.message;
                      });
                    }
                  },
            child: Text(busy
                ? trLang(lang, 'Submitting…', 'सबमिट हो रहा है…', 'सबमिट होत आहे…')
                : trLang(lang, 'Submit Rating', 'रेटिंग सबमिट करें', 'रेटिंग सबमिट करा')),
          ),
        ],
      ),
    ),
  );
  return ok ?? false;
}
