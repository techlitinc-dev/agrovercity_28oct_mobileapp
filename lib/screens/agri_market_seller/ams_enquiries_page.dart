// ==========================================================================
// AGRI MARKET SELLER PAGE (docs/04) — Enquiry Management
// Web parity: /agriMarketSeller/enquiries (EnquiriesView.tsx) — search +
// from/to date filters, respond ("Your response to the farmer…") and
// convert actions.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AmsEnquiriesPage extends StatefulWidget {
  final String lang;
  const AmsEnquiriesPage({super.key, this.lang = 'en'});

  @override
  State<AmsEnquiriesPage> createState() => _AmsEnquiriesPageState();
}

class _AmsEnquiriesPageState extends State<AmsEnquiriesPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  List<Map<String, dynamic>> _enquiries = [];
  final _searchCtrl = TextEditingController();
  String fromDate = '';
  String toDate = '';
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getAmsEnquiries();
    if (!mounted) return;
    setState(() {
      _enquiries = rows;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _visible {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _enquiries.where((e) {
      if (q.isNotEmpty) {
        final hay =
            '${strOf(e, ['id', 'enquiryId'])} ${strOf(e, ['name', 'buyerName', 'farmerName'])} ${strOf(e, ['productTitle', 'product', 'title'])}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      final created = strOf(e, ['createdAt']).split('T').first;
      if (fromDate.isNotEmpty && created.compareTo(fromDate) < 0) return false;
      if (toDate.isNotEmpty && created.compareTo(toDate) > 0) return false;
      return true;
    }).toList();
  }

  Future<void> _respond(Map<String, dynamic> e) async {
    final id = strOf(e, ['id', 'enquiryId']);
    final ctrl = TextEditingController();
    var busy = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Respond to enquiry', 'पूछताछ का जवाब', 'चौकशीला उत्तर'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            onChanged: (_) => setDlg(() {}),
            decoration: farmerInputDeco(trLang(widget.lang, 'Your response to the farmer…',
                'किसान को आपका जवाब…', 'शेतकऱ्याला तुमचे उत्तर…')),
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
                        await ApiService.respondAmsEnquiry(id, ctrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Response sent.', 'जवाब भेजा गया।', 'उत्तर पाठवले.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (err) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, err.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Send Response', 'जवाब भेजें', 'उत्तर पाठवा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _convert(Map<String, dynamic> e) async {
    final id = strOf(e, ['id', 'enquiryId']);
    setState(() => _busyId = id);
    try {
      await ApiService.convertAmsEnquiry(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Enquiry converted.', 'पूछताछ कन्वर्ट हुई।', 'चौकशी कन्व्हर्ट झाली.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (err) {
      if (mounted) farmerToast(context, err.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Enquiry Management', 'पूछताछ प्रबंधन', 'चौकशी व्यवस्थापन'),
      subtitle: trLang(
        widget.lang,
        'Respond to buyer enquiries & convert them to orders',
        'खरीदार पूछताछ का जवाब दें और ऑर्डर में बदलें',
        'खरेदीदार चौकशीला उत्तर द्या व ऑर्डरमध्ये बदला',
      ),
      icon: Icons.help_outline_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: farmerInputDeco(
              trLang(widget.lang, 'Search (ID / name / product)', 'खोजें (ID / नाम / प्रोडक्ट)', 'शोधा (ID / नाव / प्रोडक्ट)'),
              icon: Icons.search_rounded,
              hint: 'enq_…, Ramesh, Vermicompost',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _dateField(trLang(widget.lang, 'From date', 'तारीख से', 'तारीखेपासून'), fromDate, (v) => fromDate = v)),
              const SizedBox(width: 8),
              Expanded(child: _dateField(trLang(widget.lang, 'To date', 'तारीख तक', 'तारीखपर्यंत'), toDate, (v) => toDate = v)),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          else if (visible.isEmpty)
            farmerEmptyState(
              Icons.help_outline_rounded,
              trLang(widget.lang, 'No enquiries here yet.', 'अभी कोई पूछताछ नहीं।', 'अजून चौकशी नाही.'),
              trLang(
                widget.lang,
                'Buyer enquiries on your products will appear here.',
                'आपके प्रोडक्ट पर खरीदारों की पूछताछ यहां दिखेगी।',
                'तुमच्या प्रोडक्टवरील खरेदीदार चौकशी येथे दिसेल.',
              ),
              _accent,
            )
          else
            ...visible.map((e) {
              final id = strOf(e, ['id', 'enquiryId']);
              final status = strOf(e, ['status'], 'new');
              return farmerCard(
                borderColor: const Color(0xFFFED7AA),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(strOf(e, ['productTitle', 'product', 'title'],
                                  trLang(widget.lang, 'Enquiry', 'पूछताछ', 'चौकशी')),
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                        ),
                        farmerStatusChip(status, status == 'converted' ? const Color(0xFF059669) : _accent),
                      ],
                    ),
                    Text(
                      [
                        '#$id',
                        strOf(e, ['name', 'buyerName', 'farmerName']),
                        strOf(e, ['createdAt']).split('T').first,
                      ].where((x) => x.isNotEmpty).join(' · '),
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                    ),
                    if (strOf(e, ['message', 'note']).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text('“${strOf(e, ['message', 'note'])}”',
                            style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF475569))),
                      ),
                    if (strOf(e, ['response']).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          '${trLang(widget.lang, 'Your response', 'आपका जवाब', 'तुमचे उत्तर')}: ${strOf(e, ['response'])}',
                          style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF0369A1)),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _respond(e),
                          icon: const Icon(Icons.reply_rounded, size: 13),
                          label: Text(trLang(widget.lang, 'Respond', 'जवाब दें', 'उत्तर द्या')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF475569),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                          ),
                        ),
                        if (status != 'converted')
                          ElevatedButton.icon(
                            onPressed: _busyId == id ? null : () => _convert(e),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 13),
                            label: Text(trLang(widget.lang, 'Convert to order', 'ऑर्डर में बदलें', 'ऑर्डरमध्ये बदला')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _dateField(String label, String value, void Function(String) onPicked) {
    return Builder(
      builder: (ctx) => InkWell(
        onTap: () async {
          final now = DateTime.now();
          final d = await showDatePicker(
              context: ctx, initialDate: now, firstDate: DateTime(now.year - 2), lastDate: DateTime(now.year + 1));
          if (d != null) {
            onPicked(
                '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
            setState(() {});
          }
        },
        child: InputDecorator(
          decoration: farmerInputDeco(label),
          child: Text(value.isEmpty ? 'mm/dd/yyyy' : value,
              style: GoogleFonts.inter(
                  fontSize: 11, color: value.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF0F172A))),
        ),
      ),
    );
  }
}
