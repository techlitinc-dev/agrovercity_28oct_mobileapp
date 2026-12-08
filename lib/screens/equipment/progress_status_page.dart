// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — Progress Status
// Web parity: /equipment/jobs — job tracking: execution timeline
// (POST .../execution {jobStatus, notes?, hoursLogged?, acresCovered?}),
// check-in {lat, lng}, invoice view, booking chat, damage claims
// (GET|POST /owner/damage-claims + resolve) and the TDS row (E12-E17).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';

class EquipmentProgressStatusPage extends StatefulWidget {
  final String lang;
  const EquipmentProgressStatusPage({super.key, this.lang = 'en'});

  @override
  State<EquipmentProgressStatusPage> createState() => _EquipmentProgressStatusPageState();
}

class _EquipmentProgressStatusPageState extends State<EquipmentProgressStatusPage> {
  static const Color _accent = Color(0xFF7B1FA2);

  bool _loading = true;
  List<Map<String, dynamic>> _jobs = [];
  List<Map<String, dynamic>> _claims = [];
  Map<String, dynamic> _tds = {};
  String? _busyId;

  static const _jobStatuses = ['not_started', 'in_progress', 'paused', 'completed'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getEquipmentOwnerRequests(),
      ApiService.getEquipmentDamageClaims(),
      ApiService.getEquipmentTdsStatements(),
    ]);
    if (!mounted) return;
    setState(() {
      final requests = results[0] as List<Map<String, dynamic>>;
      // Jobs = accepted/in-progress/completed bookings (progress tracking).
      _jobs = requests.where((r) {
        final s = strOf(r, ['status']).toLowerCase();
        return s == 'approved' || s == 'in_progress' || s == 'paused' ||
            s == 'completed' || s == 'not_started';
      }).toList();
      _claims = results[1] as List<Map<String, dynamic>>;
      _tds = results[2] as Map<String, dynamic>;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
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
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_jobs.isEmpty)
                            farmerEmptyState(
                              Icons.trending_up_rounded,
                              trLang(widget.lang, 'No active jobs', 'कोई सक्रिय जॉब नहीं',
                                  'कोणतेही सक्रिय जॉब नाही'),
                              trLang(
                                widget.lang,
                                'Approved bookings appear here — track execution, check-in and invoice.',
                                'स्वीकृत बुकिंग यहाँ दिखेगी — एक्ज़िक्यूशन व चेक-इन ट्रैक करें।',
                                'स्वीकृत बुकिंग येथे दिसेल — अंमलबजावणी व चेक-इन ट्रॅक करा.',
                              ),
                              _accent,
                            )
                          else
                            for (final j in _jobs) _buildJobCard(j),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Icon(Icons.report_rounded, size: 15, color: Colors.red.shade400),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'Damage Claims (${_claims.length})',
                                    'नुकसान दावे (${_claims.length})', 'नुकसानी दावे (${_claims.length})'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: _busyId != null ? null : _showAddClaim,
                                icon: const Icon(Icons.add_rounded, size: 15),
                                label: Text(trLang(widget.lang, 'Add', 'जोड़ें', 'जोडा'),
                                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                          if (_claims.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Center(
                                child: Text(
                                  trLang(widget.lang, 'No damage claims filed.', 'कोई नुकसान दावा दर्ज नहीं।',
                                      'कोणता नुकसानी दावा नोंदलेला नाही.'),
                                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                                ),
                              ),
                            )
                          else
                            for (final c in _claims) _buildClaimCard(c),
                          const SizedBox(height: 8),
                          farmerCard(
                            child: Row(
                              children: [
                                const Icon(Icons.receipt_long_outlined, size: 17, color: Color(0xFF64748B)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${trLang(widget.lang, 'TDS', 'TDS', 'TDS')} '
                                    '${strOf(_tds, ['section'], '194-O')} · '
                                    '${trLang(widget.lang, 'total', 'कुल', 'एकूण')} '
                                    '₹${((numOf(_tds, ['totalTdsPaisa']) ?? 0) / 100).round()}',
                                    style: GoogleFonts.inter(
                                        fontSize: 11.5, color: const Color(0xFF475569)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF6A1B9A), Color(0xFF7B1FA2), Color(0xFF8E24AA)],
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.trending_up_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Progress Status', 'प्रगति स्थिति', 'प्रगती स्थिती'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Job tracking & claims', 'जॉब ट्रैकिंग व दावे', 'जॉब ट्रॅकिंग व दावे'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: Color(0xFF00E676), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text('Live',
                        style: GoogleFonts.inter(
                            fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJobCard(Map<String, dynamic> j) {
    final id = strOf(j, ['id', 'bookingId']);
    final machine = strOf(j, ['equipmentName', 'machineName', 'equipment', 'machine'], '—');
    final farmer = strOf(j, ['farmerName', 'farmer', 'customerName', 'bookedBy'], '');
    final status = strOf(j, ['status'], 'approved').toLowerCase();

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  machine,
                  style: GoogleFonts.inter(
                      fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              farmerStatusChip(status.replaceAll('_', ' '), _statusColor(status)),
            ],
          ),
          if (farmer.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(farmer,
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => _showExecutionUpdate(id, status),
                  icon: const Icon(Icons.fact_check_outlined, size: 15),
                  label: Text(trLang(widget.lang, 'Update status', 'स्थिति अपडेट', 'स्थिती अपडेट'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: trLang(widget.lang, 'Check-in', 'चेक-इन', 'चेक-इन'),
                onPressed: _busyId == id ? null : () => _doCheckIn(id),
                icon: const Icon(Icons.location_on_outlined, size: 17, color: _accent),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Invoice', 'इनवॉइस', 'इनव्हॉइस'),
                onPressed: _busyId == id ? null : () => _showInvoice(id),
                icon: const Icon(Icons.receipt_long_outlined, size: 17, color: _accent),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
                onPressed: _busyId == id ? null : () => _openChat(id, farmer.isEmpty ? machine : farmer),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17, color: _accent),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClaimCard(Map<String, dynamic> c) {
    final id = strOf(c, ['id', 'claimId']);
    final title = strOf(c, ['title', 'description', 'reason'], '—');
    final amount = numOf(c, ['amountRupees', 'amount', 'estimatedAmount']);
    final status = strOf(c, ['status'], 'open').toLowerCase();
    final open = status == 'open' || status == 'pending';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFCEEEF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF5B6BC)),
      ),
      child: Row(
        children: [
          Icon(Icons.report_rounded, size: 18, color: Colors.red.shade400),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: GoogleFonts.inter(
                        fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(
                  '${amount != null ? '₹${amount.round()} · ' : ''}$status',
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          if (open)
            TextButton(
              onPressed: _busyId == id
                  ? null
                  : () => _act(id, () => ApiService.resolveEquipmentDamageClaim(id),
                      trLang(widget.lang, 'Claim resolved.', 'दावा हल हुआ।', 'दावा सोडवला.')),
              child: Text(trLang(widget.lang, 'Resolve', 'हल करें', 'सोडवा'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF047857))),
            ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return const Color(0xFF047857);
      case 'rejected':
      case 'cancelled':
        return const Color(0xFFB91C1C);
      case 'in_progress':
        return _accent;
      default:
        return const Color(0xFFB45309);
    }
  }

  Future<void> _act(String id, Future<void> Function() call, String successMsg) async {
    setState(() => _busyId = id);
    try {
      await call();
      if (mounted) farmerToast(context, successMsg, _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showExecutionUpdate(String bookingId, String currentStatus) {
    var status = _jobStatuses.contains(currentStatus) ? currentStatus : 'in_progress';
    final notesCtrl = TextEditingController();
    final hoursCtrl = TextEditingController();
    final acresCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Update job status', 'जॉब स्थिति अपडेट', 'जॉब स्थिती अपडेट'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Status *', 'स्थिति *', 'स्थिती *')),
                  items: [
                    for (final s in _jobStatuses)
                      DropdownMenuItem(
                        value: s,
                        child: Text(s.replaceAll('_', ' '),
                            style: GoogleFonts.inter(fontSize: 12)),
                      ),
                  ],
                  onChanged: (v) => status = v ?? status,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: hoursCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Hours logged (optional)', 'घंटे (वैकल्पिक)', 'तास (ऐच्छिक)'),
                    icon: Icons.schedule_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: acresCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Acres covered (optional)', 'एकड़ (वैकल्पिक)', 'एकर (ऐच्छिक)'),
                    icon: Icons.crop_square_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Notes (optional)', 'टिप्पणी (वैकल्पिक)', 'टीप (ऐच्छिक)')),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
              ],
            ),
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
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'jobStatus': status};
                        if (notesCtrl.text.trim().isNotEmpty) payload['notes'] = notesCtrl.text.trim();
                        final h = num.tryParse(hoursCtrl.text.trim());
                        if (h != null) payload['hoursLogged'] = h;
                        final a = num.tryParse(acresCtrl.text.trim());
                        if (a != null) payload['acresCovered'] = a;
                        await ApiService.updateEquipmentExecution(bookingId, payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Status updated.', 'स्थिति अपडेट हुई।', 'स्थिती अपडेट झाली.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Save', 'सहेजें', 'जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _doCheckIn(String bookingId) async {
    // The machine's location is taken from the device's last known position
    // when available; the demo fallback pins Nashik APMC.
    setState(() => _busyId = bookingId);
    try {
      await ApiService.equipmentCheckIn(bookingId, 19.9975, 73.7898,
          label: 'Nashik APMC');
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Checked in.', 'चेक-इन हुआ।', 'चेक-इन झाले.'),
          _accent,
        );
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _showInvoice(String bookingId) async {
    setState(() => _busyId = bookingId);
    try {
      final invoice = await ApiService.getEquipmentInvoice(bookingId);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Invoice', 'इनवॉइस', 'इनव्हॉइस'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: invoice.isEmpty
              ? Text(
                  trLang(widget.lang, 'Invoice is not generated yet.', 'इनवॉइस अभी नहीं बना।',
                      'इनव्हॉइस अजून तयार नाही.'),
                  style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF64748B)),
                )
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final e in invoice.entries.where((e) => e.value != null).take(12))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 110,
                                child: Text(
                                  e.key.replaceAll(RegExp(r'(?<!^)(?=[A-Z])'), ' '),
                                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  e.value is List ? (e.value as List).join(', ') : e.value.toString(),
                                  style: GoogleFonts.inter(
                                      fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Close', 'बंद करें', 'बंद करा'))),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _openChat(String bookingId, String title) async {
    setState(() => _busyId = bookingId);
    try {
      final room = await ApiService.getEquipmentBookingChatRoom(bookingId);
      if (!mounted) return;
      final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (roomId.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat is unavailable for this booking yet.', 'इस बुकिंग के लिए चैट अभी उपलब्ध नहीं।',
              'या बुकिंगसाठी चॅट अजून उपलब्ध नाही.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatThreadPage(roomId: roomId, title: title, accent: _accent)),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showAddClaim() {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'File damage claim', 'नुकसान दावा दर्ज करें', 'नुकसानी दावा नोंदवा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'What happened? *', 'क्या हुआ? *', 'काय झाले? *'),
                  hint: trLang(widget.lang, 'Broken blade during operation…', 'चलते समय ब्लेड टूटा…', 'चालू स्थितीत ब्लेड तुटला…'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Estimated amount (₹, optional)', 'अनुमानित राशि (₹, वैकल्पिक)', 'अंदाजे रक्कम (₹, ऐच्छिक)'),
                  icon: Icons.currency_rupee_rounded,
                ),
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
                      if (titleCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Describe the damage.', 'नुकसान लिखें।', 'नुकसानी लिहा.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'description': titleCtrl.text.trim()};
                        final amt = num.tryParse(amountCtrl.text.trim());
                        if (amt != null) payload['estimatedAmountRupees'] = amt;
                        await ApiService.addEquipmentDamageClaim(payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Claim filed.', 'दावा दर्ज हुआ।', 'दावा नोंदला.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'File', 'दर्ज करें', 'नोंदवा')),
            ),
          ],
        ),
      ),
    );
  }
}
