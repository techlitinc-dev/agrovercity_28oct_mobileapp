// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Enrollment Requests
// Web parity: /instructor/enrollment-requests — enquiries desk with
// Accept / Counter / Quote. API: I5.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class EnrollmentRequestsPage extends StatefulWidget {
  final String lang;
  const EnrollmentRequestsPage({super.key, this.lang = 'en'});

  @override
  State<EnrollmentRequestsPage> createState() => _EnrollmentRequestsPageState();
}

class _EnrollmentRequestsPageState extends State<EnrollmentRequestsPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  List<Map<String, dynamic>> _enquiries = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final enquiries = await ApiService.getTeacherEnquiries();
    if (!mounted) return;
    setState(() {
      _enquiries = enquiries;
      _loading = false;
    });
  }

  Future<void> _act(String id, String action, Map<String, dynamic>? payload, String msg) async {
    setState(() => _busyId = id);
    try {
      await ApiService.teacherEnquiryAction(id, action, payload: payload);
      if (mounted) farmerToast(context, msg, _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _header(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : _enquiries.isEmpty
                        ? farmerEmptyState(
                            Icons.how_to_reg_outlined,
                            trLang(widget.lang, 'No enrollment requests', 'कोई नामांकन अनुरोध नहीं', 'कोणतीही अ‍ॅडमिशन विनंती नाही'),
                            trLang(widget.lang, 'Student enrollment requests appear here — accept or counter them.',
                                'छात्रों के नामांकन अनुरोध यहाँ दिखेंगे।', 'विद्यार्थ्यांच्या अ‍ॅडमिशन विनंत्या येथे दिसतील.'),
                            _accent,
                          )
                        : Column(
                            children: [
                              for (final e in _enquiries) _card(e),
                            ],
                          ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF00838F), Color(0xFF0097A7), Color(0xFF00ACC1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 14, 16),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Enrollment Requests', 'नामांकन अनुरोध', 'अ‍ॅडमिशन विनंत्या'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Accept, counter or quote', 'स्वीकारें, काउंटर या कोट', 'स्वीकारा, काउंटर किंवा कोट'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> e) {
    final id = strOf(e, ['id', 'enquiryId']);
    final name = strOf(e, ['name', 'studentName', 'fromName'], '—');
    final course = strOf(e, ['courseTitle', 'course'], '');
    final message = strOf(e, ['message', 'note'], '');
    final status = strOf(e, ['status'], 'open').toLowerCase();
    final actionable = status == 'open' || status.isEmpty;

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name,
                    style: GoogleFonts.inter(
                        fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
              ),
              farmerStatusChip(
                status.isEmpty ? 'open' : status,
                actionable ? const Color(0xFFB45309) : const Color(0xFF64748B),
              ),
            ],
          ),
          if (course.isNotEmpty)
            Text(course, style: GoogleFonts.inter(fontSize: 11, color: _accent)),
          if (message.isNotEmpty)
            Text(message,
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          if (actionable) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _busyId == id
                        ? null
                        : () => _act(id, 'accept', null,
                            trLang(widget.lang, 'Request accepted.', 'अनुरोध स्वीकारा।', 'विनंती स्वीकारली.')),
                    child: Text(trLang(widget.lang, 'Accept', 'स्वीकारें', 'स्वीकारा'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _busyId == id ? null : () => _amountDialog(e, 'counter'),
                    child: Text(trLang(widget.lang, 'Counter', 'काउंटर', 'काउंटर'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF475569),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _busyId == id ? null : () => _amountDialog(e, 'quote'),
                    child: Text(trLang(widget.lang, 'Quote', 'कोट', 'कोट'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _amountDialog(Map<String, dynamic> e, String action) {
    final id = strOf(e, ['id', 'enquiryId']);
    final amountCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            action == 'counter'
                ? trLang(widget.lang, 'Counter offer (₹)', 'काउंटर (₹)', 'काउंटर (₹)')
                : trLang(widget.lang, 'Quote (₹)', 'कोट (₹)', 'कोट (₹)'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Amount *', 'राशि *', 'रक्कम *'),
                    icon: Icons.currency_rupee_rounded),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      final amount = num.tryParse(amountCtrl.text.trim());
                      if (amount == null || amount <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter a valid amount.', 'मान्य राशि दर्ज करें।', 'वैध रक्कम टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.teacherEnquiryAction(id, action,
                            payload: {'amountRupees': amount});
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) farmerToast(context, '$action sent.', _accent);
                        await _load();
                      } on ApiException catch (ex) {
                        setDlg(() {
                          busy = false;
                          error = ex.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Send', 'भेजें', 'पाठवा')),
            ),
          ],
        ),
      ),
    );
  }
}
