// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — Booking Request (singular, verbatim)
// Web parity: /equipment/requests — incoming rental requests with
// Approve / Counter / Reject (reason). API: GET /v1/equipment/owner/requests
// + /v1/equipment/bookings/pending; POST .../approve | reject {reason} |
// counter {revisedRateRupees, rateType?, reason?, validityHours?} (E8-E11).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'progress_status_page.dart';

class EquipmentBookingRequestsPage extends StatefulWidget {
  final String lang;
  const EquipmentBookingRequestsPage({super.key, this.lang = 'en'});

  @override
  State<EquipmentBookingRequestsPage> createState() => _EquipmentBookingRequestsPageState();
}

class _EquipmentBookingRequestsPageState extends State<EquipmentBookingRequestsPage> {
  static const Color _accent = Color(0xFF7B1FA2);

  bool _loading = true;
  List<Map<String, dynamic>> _requests = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getEquipmentOwnerRequests(),
      ApiService.getEquipmentPendingBookings(),
    ]);
    if (!mounted) return;
    setState(() {
      final a = results[0];
      final b = results[1];
      // Dedupe by id — both endpoints can surface the same booking.
      final seen = <String>{};
      _requests = [...a, ...b].where((r) => seen.add(strOf(r, ['id', 'bookingId']))).toList();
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
                    : _requests.isEmpty
                        ? farmerEmptyState(
                            Icons.assignment_outlined,
                            trLang(widget.lang, 'No booking requests', 'कोई बुकिंग अनुरोध नहीं',
                                'कोणतेही बुकिंग विनंती नाही'),
                            trLang(
                              widget.lang,
                              'Rental requests from farmers appear here — approve to start a job.',
                              'किसानों के किराया अनुरोध यहाँ दिखेंगे — जॉब शुरू करने के लिए स्वीकारें।',
                              'शेतकऱ्यांच्या भाडे विनंत्या येथे दिसतील — जॉब सुरू करण्यासाठी स्वीकारा.',
                            ),
                            _accent,
                          )
                        : Column(
                            children: [
                              for (final r in _requests) _buildRequestCard(r),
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
                child: const Icon(Icons.assignment_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Booking Request', 'बुकिंग अनुरोध', 'बुकिंग विनंती'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Incoming rental requests', 'आने वाले किराया अनुरोध', 'येणाऱ्या भाडे विनंत्या'),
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

  Widget _buildRequestCard(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'bookingId']);
    final farmer = strOf(r, ['farmerName', 'farmer', 'customerName', 'bookedBy', 'requesterName'], '—');
    final machine = strOf(r, ['equipmentName', 'machineName', 'equipment', 'machine'], '—');
    final date = strOf(r, ['date', 'bookingDate', 'startDate', 'neededOn']);
    final hours = numOf(r, ['hours', 'durationHours']);
    final acres = numOf(r, ['acres', 'acreage']);
    final rate = numOf(r, ['rateRupees', 'agreedRate', 'hourlyRate', 'offeredRate']);
    final status = strOf(r, ['status'], 'pending').toLowerCase();
    final actionable = status == 'pending' || status == 'requested' || status == 'countered';

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFFF3E5F5),
                child: Text(
                  farmer.isNotEmpty ? farmer[0].toUpperCase() : '?',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: _accent),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(farmer,
                        style: GoogleFonts.inter(
                            fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text(machine,
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              farmerStatusChip(status, _statusColor(status)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (date.isNotEmpty) _chip(Icons.event_rounded, date),
              if (hours != null) _chip(Icons.schedule_rounded, '${hours.round()} ${trLang(widget.lang, 'hrs', 'घं', 'तास')}'),
              if (acres != null) _chip(Icons.crop_square_rounded, '${acres.toStringAsFixed(acres % 1 == 0 ? 0 : 1)} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}'),
              if (rate != null) _chip(Icons.currency_rupee_rounded, '${rate.round()}/${trLang(widget.lang, 'hr', 'घं', 'तास')}'),
            ],
          ),
          const SizedBox(height: 10),
          if (actionable)
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _busyId == id
                        ? null
                        : () => _act(id, () => ApiService.approveEquipmentBooking(id),
                            trLang(widget.lang, 'Booking approved.', 'बुकिंग स्वीकारी।', 'बुकिंग स्वीकारली.')),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(trLang(widget.lang, 'Approve', 'स्वीकारें', 'स्वीकारा'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _busyId == id ? null : () => _showCounterDialog(r),
                    child: Text(trLang(widget.lang, 'Counter', 'काउंटर', 'काउंटर'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade600,
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _busyId == id ? null : () => _showRejectDialog(id),
                    child: Text(trLang(widget.lang, 'Reject', 'अस्वीकार', 'नाकारा'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            )
          else
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 6),
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EquipmentProgressStatusPage()),
              ).then((_) => _load()),
              icon: const Icon(Icons.trending_up_rounded, size: 15),
              label: Text(trLang(widget.lang, 'Open in Progress Status', 'प्रगति में खोलें', 'प्रगतीत उघडा'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
      case 'in_progress':
      case 'completed':
        return const Color(0xFF047857);
      case 'rejected':
      case 'cancelled':
        return const Color(0xFFB91C1C);
      default:
        return const Color(0xFFB45309);
    }
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3E5F5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _accent),
          const SizedBox(width: 4),
          Text(text,
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF4A148C))),
        ],
      ),
    );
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

  void _showRejectDialog(String bookingId) {
    final reasonCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Reject request', 'अनुरोध अस्वीकार करें', 'विनंती नाकारा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Reason (required)', 'कारण (आवश्यक)', 'कारण (आवश्यक)'),
                  hint: trLang(widget.lang, 'Machine busy that day…', 'उस दिन मशीन व्यस्त…', 'त्या दिवशी यंत्र व्यस्त…'),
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
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (reasonCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter a reason.', 'कारण दर्ज करें।', 'कारण टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.rejectEquipmentBooking(bookingId, reasonCtrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Request rejected.', 'अनुरोध अस्वीकारित।', 'विनंती नाकारली.'),
                            Colors.red.shade600,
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
              child: Text(trLang(widget.lang, 'Reject', 'अस्वीकार', 'नाकारा')),
            ),
          ],
        ),
      ),
    );
  }

  void _showCounterDialog(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'bookingId']);
    final rateCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Counter offer', 'काउंटर ऑफर', 'काउंटर ऑफर'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Revised rate (₹/hr) *', 'संशोधित भाव (₹/घं.) *', 'सुधारित भाव (₹/तास) *'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Reason (optional)', 'कारण (वैकल्पिक)', 'कारण (ऐच्छिक)'),
                  hint: trLang(widget.lang, 'Fuel prices up this week…', 'इस सप्ताह ईंधन महंगा…', 'या आठवड्यात इंधन महाग…'),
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
                      final rate = num.tryParse(rateCtrl.text.trim());
                      if (rate == null || rate <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter a valid rate.', 'मान्य भाव दर्ज करें।', 'वैध भाव टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'revisedRateRupees': rate};
                        if (reasonCtrl.text.trim().isNotEmpty) payload['reason'] = reasonCtrl.text.trim();
                        await ApiService.counterEquipmentBooking(id, payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Counter sent.', 'काउंटर भेजा गया।', 'काउंटर पाठवला.'),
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
              child: Text(trLang(widget.lang, 'Send', 'भेजें', 'पाठवा')),
            ),
          ],
        ),
      ),
    );
  }
}
