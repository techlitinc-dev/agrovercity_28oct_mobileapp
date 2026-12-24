// ==========================================================================
// Shared land-connection dialogs (docs/02) — "Update Lease Outcome",
// "Rate the landlord", "Report an Issue" for a land lease request.
// Used by RentLandPage (web /farmer/land) and MyConnectionsPage
// (web FarmerLandConnectionsSection) — labels verbatim from the website.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

const Color kLandAccent = Color(0xFF059669);

Future<void> _pickDialogDate(BuildContext context, void Function(String iso) onPicked) async {
  final now = DateTime.now();
  final d = await showDatePicker(
    context: context,
    initialDate: now,
    firstDate: DateTime(now.year - 1),
    lastDate: DateTime(now.year + 5),
  );
  if (d != null) {
    onPicked('${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}');
  }
}

/// "Update Lease Outcome" — POST /v1/land/lease-requests/{id}/outcome
/// (stillInContact | dealDone | didNotHappen | withdrawn + optional terms).
void showLandOutcomeDialog(
  BuildContext context,
  String lang,
  Map<String, dynamic> r, {
  VoidCallback? onSaved,
}) {
  final id = strOf(r, ['id', '_id']);
  String outcome = 'stillInContact';
  String startDate = '';
  String endDate = '';
  final rentCtrl = TextEditingController();
  String rentUnit = strOf(r, ['offeredRentUnit'], 'perAcrePerYear');
  final notesCtrl = TextEditingController();
  var saving = false;

  final choices = <(String, String)>[
    ('stillInContact', trLang(lang, 'Still in contact', 'अभी भी संपर्क में', 'अजूनही संपर्कात')),
    ('dealDone', trLang(lang, 'Lease completed offline', 'लीज़ ऑफ़लाइन पूरी हुई', 'लीज ऑफलाइन पूर्ण झाली')),
    ('didNotHappen', trLang(lang, 'Did not happen', 'हुआ नहीं', 'झाले नाही')),
    ('withdrawn', trLang(lang, 'Withdrawn', 'वापस लिया', 'मागे घेतले')),
  ];

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Text(trLang(lang, 'Update Lease Outcome', 'लीज़ परिणाम अपडेट करें', 'लीज निकाल अपडेट करा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                trLang(
                  lang,
                  'Your own report of what happened — never a payment record or legal proof.',
                  'घटित घटना की आपकी अपनी रिपोर्ट — भुगतान रिकॉर्ड या कानूनी प्रमाण नहीं।',
                  'घडलेल्या गोष्टीचा तुमचा स्वतःचा अहवाल — पेमेंट रेकॉर्ड किंवा कायदेशीर पुरावा नाही.',
                ),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              RadioGroup<String>(
                groupValue: outcome,
                onChanged: (v) => setDlg(() => outcome = v ?? outcome),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: choices
                      .map(
                        (c) => RadioListTile<String>(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(c.$2, style: GoogleFonts.inter(fontSize: 12)),
                          value: c.$1,
                        ),
                      )
                      .toList(),
                ),
              ),
              const Divider(),
              Text(
                trLang(lang, 'Optional — user-reported only', 'वैकल्पिक — केवल उपयोगकर्ता-रिपोर्ट',
                    'ऐच्छिक — केवळ वापरकर्ता-अहवाल'),
                style: GoogleFonts.inter(
                    fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDialogDate(ctx, (iso) => setDlg(() => startDate = iso)),
                      child: InputDecorator(
                        decoration:
                            farmerInputDeco(trLang(lang, 'Lease start', 'लीज़ शुरुआत', 'लीज सुरुवात')),
                        child: Text(startDate.isEmpty ? 'mm/dd/yyyy' : startDate,
                            style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: startDate.isEmpty
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF0F172A))),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDialogDate(ctx, (iso) => setDlg(() => endDate = iso)),
                      child: InputDecorator(
                        decoration:
                            farmerInputDeco(trLang(lang, 'Lease end', 'लीज़ समाप्ति', 'लीज समाप्ती')),
                        child: Text(endDate.isEmpty ? 'mm/dd/yyyy' : endDate,
                            style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: endDate.isEmpty
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF0F172A))),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: rentCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(
                          trLang(lang, 'Final rent (₹)', 'अंतिम किराया (₹)', 'अंतिम भाडे (₹)')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: rentUnit,
                      isExpanded: true,
                      decoration: farmerInputDeco(trLang(lang, 'Unit', 'इकाई', 'एकक')),
                      items: [
                        DropdownMenuItem(
                            value: 'perAcrePerYear',
                            child: Text(
                                trLang(lang, 'Per acre / year', 'प्रति एकड़ / वर्ष', 'प्रति एकर / वर्ष'),
                                style: const TextStyle(fontSize: 11.5))),
                        DropdownMenuItem(
                            value: 'totalPerYear',
                            child: Text(trLang(lang, 'Total / year', 'कुल / वर्ष', 'एकूण / वर्ष'),
                                style: const TextStyle(fontSize: 11.5))),
                      ],
                      onChanged: (v) => setDlg(() => rentUnit = v ?? rentUnit),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                    trLang(lang, 'Notes (optional)', 'नोट्स (वैकल्पिक)', 'टिपा (ऐच्छिक)')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kLandAccent, foregroundColor: Colors.white),
            onPressed: saving
                ? null
                : () async {
                    setDlg(() => saving = true);
                    final rent = double.tryParse(rentCtrl.text);
                    try {
                      await ApiService.recordLeaseOutcome(
                        id,
                        outcome: outcome,
                        notes: notesCtrl.text.trim(),
                        finalStartDate: startDate,
                        finalEndDate: endDate,
                        finalRentRupees: (rent != null && rent > 0) ? rent : null,
                        finalRentUnit: (rent != null && rent > 0) ? rentUnit : null,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        farmerToast(
                            context,
                            trLang(lang, 'Outcome updated.', 'परिणाम अपडेट हुआ।', 'निकाल अपडेट झाला.'),
                            kLandAccent);
                      }
                      onSaved?.call();
                    } on ApiException catch (e) {
                      setDlg(() => saving = false);
                      if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                    }
                  },
            child: Text(saving
                ? trLang(lang, 'Saving…', 'सहेजा जा रहा है…', 'जतन होत आहे…')
                : trLang(lang, 'Save Outcome', 'परिणाम सहेजें', 'निकाल जतन करा')),
          ),
        ],
      ),
    ),
  );
}

/// "Rate the landlord" — POST /v1/ratings {bookingKind: land_lease}.
void showLandRateDialog(BuildContext context, String lang, Map<String, dynamic> r) {
  final id = strOf(r, ['id', '_id']);
  var stars = 5;
  final commentCtrl = TextEditingController();
  var saving = false;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Text(trLang(lang, 'Rate the landlord', 'मालिक को रेट करें', 'मालकांना रेट द्या'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${strOf(r, ['listingVillage'], trLang(lang, 'Farmland', 'खेत', 'शेत'))} — ${trLang(lang, 'one rating per connection', 'प्रति कनेक्शन एक रेटिंग', 'प्रति कनेक्शन एक रेटिंग')}',
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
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
              controller: commentCtrl,
              maxLines: 2,
              decoration: farmerInputDeco(
                  trLang(lang, 'Review (optional)', 'समीक्षा (वैकल्पिक)', 'आढावा (ऐच्छिक)')),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.white),
            onPressed: saving
                ? null
                : () async {
                    setDlg(() => saving = true);
                    try {
                      // bookingKind 'lead_connection' — the live RatingIn enum
                      // has no 'land_lease' (it 422'd on every try); a lease
                      // rating rides the connection kind.
                      await ApiService.submitRating(
                        bookingKind: 'lead_connection',
                        bookingId: id,
                        stars: stars,
                        comment: commentCtrl.text.trim(),
                        targetRole: null,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        farmerToast(
                          context,
                          trLang(lang, 'Thanks! Your rating was recorded.',
                              'धन्यवाद! आपकी रेटिंग दर्ज हो गई।', 'धन्यवाद! तुमची रेटिंग नोंदवली गेली.'),
                          kLandAccent,
                        );
                      }
                    } on ApiException catch (e) {
                      setDlg(() => saving = false);
                      if (context.mounted) farmerToast(context, e.message, Colors.red.shade700);
                    }
                  },
            child: Text(trLang(lang, 'Submit Rating', 'रेटिंग सबमिट करें', 'रेटिंग सबमिट करा')),
          ),
        ],
      ),
    ),
  );
}

/// "Report an Issue" — POST /v1/land/reports (6 web categories).
void showLandReportDialog(BuildContext context, String lang, Map<String, dynamic> r) {
  final categories = <(String, String)>[
    ('falseListing', trLang(lang, 'Suspected false listing', 'संदिग्ध झूठी लिस्टिंग', 'संशयित खोटी लिस्टिंग')),
    ('ownershipConcern', trLang(lang, 'Ownership / document concern', 'स्वामित्व / दस्तावेज़ चिंता', 'मालकी / कागदपत्रे समस्या')),
    ('conduct', trLang(lang, 'Landlord / farmer conduct', 'मालिक / किसान आचरण', 'मालक / शेतकरी वर्तन')),
    ('paymentDispute', trLang(lang, 'Payment dispute (user-reported)', 'भुगतान विवाद (उपयोगकर्ता-रिपोर्ट)', 'पेमेंट वाद (वापरकर्ता-अहवाल)')),
    ('landCondition', trLang(lang, 'Land-condition concern', 'ज़मीन की स्थिति चिंता', 'जमिनीच्या स्थितीची समस्या')),
    ('other', trLang(lang, 'Other', 'अन्य', 'इतर')),
  ];
  String category = 'falseListing';
  final detailsCtrl = TextEditingController();
  var saving = false;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Text(trLang(lang, 'Report an Issue', 'समस्या रिपोर्ट करें', 'समस्या नोंदवा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                trLang(
                  lang,
                  'Moderation reviews reports — this does not freeze payments, decide ownership, or determine liability.',
                  'मॉडरेशन रिपोर्ट की समीक्षा करता है — यह भुगतान रोकता नहीं, स्वामित्व या दायित्व तय नहीं करता।',
                  'मॉडरेशन अहवालांचे पुनरावलोकन करते — यामुळे पेमेंट थांबत नाही, मालकी किंवा जबाबदारी ठरत नाही.',
                ),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              RadioGroup<String>(
                groupValue: category,
                onChanged: (v) => setDlg(() => category = v ?? category),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: categories
                      .map(
                        (c) => RadioListTile<String>(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(c.$2, style: GoogleFonts.inter(fontSize: 12)),
                          value: c.$1,
                        ),
                      )
                      .toList(),
                ),
              ),
              TextField(
                controller: detailsCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                    trLang(lang, 'Details (optional)', 'विवरण (वैकल्पिक)', 'तपशील (ऐच्छिक)')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: saving
                ? null
                : () async {
                    setDlg(() => saving = true);
                    try {
                      await ApiService.reportLandIssue(
                        targetUserId: strOf(r, ['landlordId']),
                        requestId: strOf(r, ['id', '_id']),
                        category: category,
                        details: detailsCtrl.text.trim(),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        farmerToast(
                            context,
                            trLang(
                                lang,
                                'Issue reported — moderation will review it.',
                                'समस्या रिपोर्ट हुई — मॉडरेशन समीक्षा करेगा।',
                                'समस्या नोंदवली — मॉडरेशन पुनरावलोकन करेल.'),
                            kLandAccent);
                      }
                    } on ApiException catch (e) {
                      setDlg(() => saving = false);
                      if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                    }
                  },
            child: Text(trLang(lang, 'Submit Report', 'रिपोर्ट सबमिट करें', 'तक्रार सबमिट करा')),
          ),
        ],
      ),
    ),
  );
}
