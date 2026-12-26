// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — Booking Request (singular, verbatim)
// Web parity: /equipment/requests — "Farmers Looking for Machines" demand
// board (GET /v1/equipment/demand-posts, Quote Your Rate → POST
// /v1/equipment/demand-posts/{post_id}/quotes) above the pending
// "Booking Requests" inbox (GET /v1/equipment/owner/requests?status=pending
// + /bookings/pending).
// 2026-12-21 fixes:
//  - Approve only on still-pending rows (`pending`/`requested`); countered
//    rows show "Waiting for farmer" + Chat (never a second /approve call →
//    no "only pending booking can be decided").
//  - Accept opens the website's "Accept & Connect Directly" dialog (direct-
//    connect terms + 4-digit MPIN when set) → POST .../approve
//    {termsAccepted: true, mpin?} → "Farmer Contact Unlocked" (Call /
//    WhatsApp / Chat).
//  - Counter sends {revisedRateRupees, reason?, validityHours?} and offers
//    to open the 1:1 chat thread for rate negotiation.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';
import 'equipment_chat_lock_sheet.dart';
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
  List<Map<String, dynamic>> _demandPosts = [];
  bool _demandLoading = true;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getEquipmentOwnerRequests(status: 'pending'),
      ApiService.getEquipmentOwnerRequests(),
      ApiService.getEquipmentPendingBookings(),
      ApiService.getEquipmentDemandPosts(),
    ]);
    if (!mounted) return;
    final merged = <Map<String, dynamic>>[
      ...results[0],
      ...results[1],
      ...results[2],
    ];
    final seen = <String>{};
    final inbox = <Map<String, dynamic>>[];
    for (final r in merged) {
      final id = strOf(r, ['id', 'bookingId']);
      if (id.isEmpty || !seen.add(id)) continue;
      final s = strOf(r, ['status'], 'pending').toLowerCase();
      // Only undecided requests belong in this inbox — accepted/in-progress/
      // completed rows live in Progress Status, and showing Approve on them
      // caused "only pending booking can be decided".
      if (s == 'pending' || s == 'requested' || s == 'countered' || s == 'counter_offered') {
        inbox.add(r);
      }
    }
    setState(() {
      _requests = inbox;
      _demandPosts = results[3];
      _demandLoading = false;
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
                          _buildDemandSection(),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Icon(Icons.assignment_rounded, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Text(
                                trLang(widget.lang, 'Booking Requests', 'बुकिंग अनुरोध', 'बुकिंग विनंत्या'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_requests.isEmpty)
                            farmerEmptyState(
                              Icons.assignment_outlined,
                              trLang(widget.lang, 'No pending requests', 'कोई लंबित अनुरोध नहीं', 'कोणत्याही प्रलंबित विनंत्या नाहीत'),
                              trLang(
                                widget.lang,
                                'New farmer requests appear here.',
                                'किसानों के नए अनुरोध यहाँ दिखेंगे।',
                                'शेतकऱ्यांच्या नवीन विनंत्या येथे दिसतील.',
                              ),
                              _accent,
                            )
                          else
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

  Widget _buildDemandSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                trLang(widget.lang, 'Farmers Looking for Machines', 'मशीन खोज रहे किसान',
                    'यंत्र शोधत असलेले शेतकरी'),
                style: GoogleFonts.inter(
                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
              ),
            ),
            Text(
              _demandLoading
                  ? '…'
                  : '${_demandPosts.length} ${trLang(widget.lang, 'open', 'खुले', 'खुले')}',
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFF94A3B8)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_demandLoading)
          farmerCard(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  trLang(widget.lang, 'Scanning farmer requests…', 'किसान अनुरोध स्कैन हो रहे हैं…',
                      'शेतकरी विनंत्या स्कॅन होत आहेत…'),
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                ),
              ),
            ),
          )
        else if (_demandPosts.isEmpty)
          farmerCard(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  trLang(
                    widget.lang,
                    'No open farmer requests right now — they appear here when a farmer posts the machine they need.',
                    'अभी कोई खुला किसान अनुरोध नहीं — जब किसान को जो मशीन चाहिए पोस्ट करेगा तो यहाँ दिखेगा।',
                    'सध्या कोणतीही खुली शेतकरी विनंती नाही — शेतकऱ्याला हवे असलेले यंत्र पोस्ट केल्यावर ते येथे दिसेल.',
                  ),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                ),
              ),
            ),
          )
        else
          for (final p in _demandPosts) _buildDemandCard(p),
      ],
    );
  }

  Widget _buildDemandCard(Map<String, dynamic> p) {
    final machineType = strOf(p, ['machineType', 'equipmentName', 'machineTypeName'], 'Machine');
    final budget = numOf(p, ['budgetPerHourRupees', 'budget']);
    final userName = strOf(p, ['userName', 'farmerName', 'user'], 'Farmer');
    final dateFrom = strOf(p, ['dateFrom', 'date', 'neededOn']);
    final dateTo = strOf(p, ['dateTo']);
    final acres = numOf(p, ['acres', 'acreage']);
    final village = strOf(p, ['village', 'location']);
    final notes = strOf(p, ['notes']);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  machineType,
                  style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (budget != null && budget > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F6EE),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF9FD8BB)),
                  ),
                  child: Text(
                    '${trLang(widget.lang, 'budget', 'बजट', 'बजेट')} ₹${budget.round()}/${trLang(widget.lang, 'hr', 'घं', 'तास')}',
                    style: GoogleFonts.inter(
                        fontSize: 9.5, fontWeight: FontWeight.w800, color: const Color(0xFF047857)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _chip(Icons.person_outline_rounded, userName),
              if (dateFrom.isNotEmpty)
                _chip(Icons.schedule_rounded, dateTo.isNotEmpty ? '$dateFrom → $dateTo' : dateFrom),
              if (acres != null && acres > 0)
                _chip(Icons.crop_square_rounded,
                    '${acres.toStringAsFixed(acres % 1 == 0 ? 0 : 1)} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')}'),
              if (village.isNotEmpty) _chip(Icons.location_on_outlined, village),
            ],
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('“$notes”',
                style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF64748B)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF047857),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onPressed: () => _showQuoteDialog(p),
              icon: const Icon(Icons.send_rounded, size: 15),
              label: Text(trLang(widget.lang, 'Quote Your Rate', 'अपना भाव उद्धृत करें', 'तुमचा भाव कोट करा'),
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  void _showQuoteDialog(Map<String, dynamic> p) {
    final id = strOf(p, ['id', 'postId']);
    final budget = numOf(p, ['budgetPerHourRupees', 'budget']);
    final rateCtrl = TextEditingController(
        text: budget != null && budget > 0 ? budget.round().toString() : '');
    final messageCtrl = TextEditingController();
    final fromCtrl = TextEditingController(text: strOf(p, ['dateFrom', 'date']));
    final toCtrl = TextEditingController(text: strOf(p, ['dateTo']));
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Quote Your Rate', 'अपना भाव उद्धृत करें', 'तुमचा भाव कोट करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: rateCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Your Rate (₹/hr)', 'आपका भाव (₹/घं.)', 'तुमचा भाव (₹/तास)'),
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: messageCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Message', 'संदेश', 'संदेश'),
                    hint: trLang(widget.lang, 'I can bring the machine on your dates…',
                        'मैं आपकी तारीखों पर मशीन ला सकता हूँ…', 'तुमच्या तारखांना यंत्र आणू शकतो…'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fromCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Available From', 'उपलब्ध से', 'उपलब्ध पासून'),
                      icon: Icons.event_rounded),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: toCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Available Until', 'उपलब्ध तक', 'उपलब्ध पर्यंत'),
                      icon: Icons.event_busy_rounded),
                ),
                const SizedBox(height: 10),
                Text(
                  trLang(
                    widget.lang,
                    'The farmer is notified with your rate and availability — they contact you directly.',
                    'किसान को आपका भाव और उपलब्धता सूचित की जाती है — वे सीधे आपसे संपर्क करते हैं।',
                    'शेतकऱ्याला तुमचा भाव व उपलब्धता कळवली जाते — ते थेट तुमच्याशी संपर्क साधतात.',
                  ),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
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
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF047857), foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'message': messageCtrl.text.trim()};
                        final rate = num.tryParse(rateCtrl.text.trim());
                        if (rate != null && rate > 0) payload['rateRupees'] = rate;
                        if (fromCtrl.text.trim().isNotEmpty) payload['availableFrom'] = fromCtrl.text.trim();
                        if (toCtrl.text.trim().isNotEmpty) payload['availableTo'] = toCtrl.text.trim();
                        await ApiService.quoteEquipmentDemandPost(id, payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Quote sent — the farmer is notified.',
                                'उद्धरण भेजा गया — किसान को सूचित किया गया।', 'कोटा पाठवला — शेतकऱ्याला कळवले.'),
                            const Color(0xFF047857),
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
              child: Text(trLang(widget.lang, 'Send Quote', 'उद्धरण भेजें', 'कोटा पाठवा')),
            ),
          ],
        ),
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
                      style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: trLang(widget.lang, 'Refresh', 'रीफ्रेश', 'रिफ्रेश'),
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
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
    final slotName = strOf(r, ['slotName']);
    final hours = numOf(r, ['hours', 'durationHours']);
    final acres = numOf(r, ['acres', 'workQuantity']);
    final unit = strOf(r, ['workUnit'], 'acres');
    final workType = strOf(r, ['workType']);
    final workLocation = strOf(r, ['workLocation']);
    final notes = strOf(r, ['notes']);
    final rate = numOf(r, ['revisedRateRupees', 'counterRateRupees', 'rateRupees', 'agreedRate', 'hourlyRate', 'priceRupees']);
    final counterReason = strOf(r, ['counterReason', 'reason']);
    final status = strOf(r, ['status'], 'pending').toLowerCase();
    final isPending = status == 'pending' || status == 'requested';
    final isCountered = status == 'countered' || status == 'counter_offered';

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
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text(
                      [machine, if (workType.isNotEmpty) workType].join(' · '),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              farmerStatusChip(
                isCountered ? trLang(widget.lang, 'Countered', 'काउंटर', 'काउंटर') : status,
                _statusColor(status),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (date.isNotEmpty || slotName.isNotEmpty)
                _chip(Icons.event_rounded, [date, slotName].where((e) => e.isNotEmpty).join(' · ')),
              if (hours != null) _chip(Icons.schedule_rounded, '${hours.round()} ${trLang(widget.lang, 'hrs', 'घं', 'तास')}'),
              if (acres != null)
                _chip(Icons.crop_square_rounded,
                    '${acres.toStringAsFixed(acres % 1 == 0 ? 0 : 1)} $unit'),
              if (rate != null)
                _chip(Icons.currency_rupee_rounded,
                    '${isCountered ? 'Counter ' : ''}₹${rate.round()}'),
              if (workLocation.isNotEmpty) _chip(Icons.location_on_outlined, workLocation),
            ],
          ),
          if (isCountered && counterReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('“$counterReason”',
                style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF64748B))),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('“$notes”',
                style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF64748B)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: 10),
          if (isPending)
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
                    onPressed: _busyId == id ? null : () => _showApproveDialog(r),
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
          else if (isCountered)
            Row(
              children: [
                Expanded(
                  child: Text(
                    trLang(widget.lang, 'Waiting for farmer to accept or decline your counter.',
                        'किसान के आपका काउंटर स्वीकार या अस्वीकार करने की प्रतीक्षा।',
                        'शेतकरी तुमचा काउंटर स्वीकार किंवा नाकारण्याची प्रतीक्षा.'),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => _openChat(id, farmer, machine),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                  label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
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
                MaterialPageRoute(builder: (_) => EquipmentProgressStatusPage(lang: widget.lang)),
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
      case 'booked':
      case 'accepted':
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

  Future<void> _showApproveDialog(Map<String, dynamic> r) async {
    final hasMpin = await ApiService.getMyHasMpin();
    if (!mounted) return;
    final approved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ApproveBookingDialog(
        lang: widget.lang,
        booking: r,
        hasMpin: hasMpin,
      ),
    );
    if (approved == null || !mounted) return;
    farmerToast(
      context,
      trLang(widget.lang, 'Request accepted — contacts unlocked, chat is open.',
          'अनुरोध स्वीकार — संपर्क अनलॉक, चैट खुली।', 'विनंती स्वीकारली — संपर्क अनलॉक, चॅट उघडली.'),
      const Color(0xFF047857),
    );
    await _load();
    if (!mounted) return;
    await _showContactUnlocked({...r, ...approved});
  }

  Future<void> _showContactUnlocked(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', 'bookingId']);
    final farmer = strOf(b, ['farmerName', 'customerName'], 'Farmer');
    final machine = strOf(b, ['equipmentName', 'machineName'], '');
    final contact = b['farmerContact'] is Map
        ? Map<String, dynamic>.from(b['farmerContact'] as Map)
        : <String, dynamic>{};
    final phone = strOf(contact, ['phone', 'mobile', 'whatsapp']);
    final roomId = strOf(b, ['chatRoomId', 'roomId']);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(trLang(widget.lang, 'Farmer Contact Unlocked', 'किसान संपर्क अनलॉक',
            'शेतकरी संपर्क अनलॉक'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(farmer, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
            Text('$machine · ${strOf(b, ['date'])} ${strOf(b, ['slotName'])}',
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF047857))),
            if (phone.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(phone, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
            ],
            const SizedBox(height: 8),
            Text(
              trLang(widget.lang,
                  'Call, WhatsApp or chat — coordinate schedule, fuel and payment directly.',
                  'कॉल, व्हॉट्सऐप या चैट — समय, ईंधन और भुगतान सीधे तय करें।',
                  'कॉल, व्हॉट्सअॅप किंवा चॅट — वेळ, इंधन व पेमेंट थेट ठरवा.'),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(trLang(widget.lang, 'Close', 'बंद करें', 'बंद करा')),
          ),
          if (phone.isNotEmpty)
            IconButton(
              tooltip: 'Call',
              onPressed: () => launchUrl(Uri.parse('tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}')),
              icon: const Icon(Icons.call_outlined, color: Color(0xFF475569)),
            ),
          if (phone.isNotEmpty)
            IconButton(
              tooltip: 'WhatsApp',
              onPressed: () {
                final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
                final d = digits.length == 10 ? '91$digits' : digits;
                launchUrl(Uri.parse('https://wa.me/$d'), mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.chat_rounded, color: Color(0xFF16A34A)),
            ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              _openChat(id, farmer, machine, knownRoomId: roomId);
            },
            icon: const Icon(Icons.forum_outlined, size: 15),
            label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
          ),
        ],
      ),
    );
  }

  Future<void> _openChat(String bookingId, String farmer, String machine, {String knownRoomId = ''}) async {
    setState(() => _busyId = bookingId);
    try {
      final roomId = knownRoomId.isNotEmpty ? knownRoomId : await ApiService.openEquipmentBookingChat(bookingId, persona: 'equipmentOwner');
      if (!mounted) return;
      if (roomId.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat unlocks once the booking is accepted.',
              'बुकिंग स्वीकार होने पर चैट खुलती है।', 'बुकिंग स्वीकार झाल्यावर चॅट उघडते.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: roomId,
            title: farmer,
            subtitle: machine,
            lang: widget.lang,
            accent: _accent,
          ),
        ),
      );
      if (mounted) await _load();
    } on ApiException catch (e) {
      if (!mounted) rethrow;
      if (e.code == 'CHAT_LOCKED') {
        // Booking not confirmed / contract not e-signed — offer the unlock
        // actions (Accept Booking / Generate Contract / E-sign / Retry).
        await showEquipmentChatLockedSheet(
          context,
          lang: widget.lang,
          bookingId: bookingId,
          isOwner: true,
          accent: _accent,
          onRetry: () => _openChat(bookingId, farmer, machine, knownRoomId: knownRoomId),
          onChanged: _load,
        );
      } else {
        farmerToast(context, e.message, Colors.red.shade700);
      }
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
          title: Text(trLang(widget.lang, 'Decline Request', 'अनुरोध अस्वीकार करें', 'विनंती नाकारा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Reason (optional but helpful)', 'कारण (वैकल्पिक पर उपयोगी)', 'कारण (ऐच्छिक पण उपयुक्त)'),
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
                      final reason = reasonCtrl.text.trim();
                      if (reason.length < 3) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter a reason (at least 3 characters).',
                            'कारण दर्ज करें (कम से कम 3 अक्षर)।', 'कारण टाका (किमान 3 अक्षरे).'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.rejectEquipmentBooking(bookingId, reason);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Request declined.', 'अनुरोध अस्वीकारित।', 'विनंती नाकारली.'),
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
              child: Text(trLang(widget.lang, 'Confirm Decline', 'अस्वीकार करें', 'नाकारा')),
            ),
          ],
        ),
      ),
    );
  }

  void _showCounterDialog(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'bookingId']);
    final farmer = strOf(r, ['farmerName', 'customerName'], 'Farmer');
    final machine = strOf(r, ['equipmentName', 'machineName'], '');
    final current = numOf(r, ['revisedRateRupees', 'rateRupees', 'priceRupees', 'hourlyRate']);
    final rateCtrl = TextEditingController(text: current != null && current > 0 ? current.round().toString() : '');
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
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                        final payload = <String, dynamic>{
                          'revisedRateRupees': rate,
                          'rateType': 'hourly',
                          'validityHours': 48,
                          if (reasonCtrl.text.trim().isNotEmpty) 'reason': reasonCtrl.text.trim(),
                        };
                        await ApiService.counterEquipmentBooking(id, payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (!mounted) return;
                        await _load();
                        if (!mounted) return;
                        final openChat = await showDialog<bool>(
                          context: context,
                          builder: (cctx) => AlertDialog(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            title: Text(trLang(widget.lang, 'Counter sent', 'काउंटर भेजा गया', 'काउंटर पाठवला'),
                                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
                            content: Text(
                              trLang(widget.lang,
                                  'Waiting for $farmer to accept or decline ₹${rate.round()}. Open chat to negotiate the final rate.',
                                  '$farmer के ₹${rate.round()} स्वीकार या अस्वीकार करने की प्रतीक्षा। अंतिम भाव पर बातचीत के लिए चैट खोलें।',
                                  '$farmer ₹${rate.round()} स्वीकार किंवा नाकारण्याची प्रतीक्षा. अंतिम दरावर चर्चेसाठी चॅट उघडा.'),
                              style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF475569)),
                            ),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(cctx, false),
                                  child: Text(trLang(widget.lang, 'Done', 'हो गया', 'झाले'))),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                                onPressed: () => Navigator.pop(cctx, true),
                                icon: const Icon(Icons.forum_outlined, size: 15),
                                label: Text(trLang(widget.lang, 'Open Chat', 'चैट खोलें', 'चॅट उघडा')),
                              ),
                            ],
                          ),
                        );
                        if (openChat == true && mounted) {
                          await _openChat(id, farmer, machine);
                        }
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

class _ApproveBookingDialog extends StatefulWidget {
  final String lang;
  final Map<String, dynamic> booking;
  final bool hasMpin;

  const _ApproveBookingDialog({
    required this.lang,
    required this.booking,
    required this.hasMpin,
  });

  @override
  State<_ApproveBookingDialog> createState() => _ApproveBookingDialogState();
}

class _ApproveBookingDialogState extends State<_ApproveBookingDialog> {
  static const Color _accent = Color(0xFF7B1FA2);

  final TextEditingController _mpinCtrl = TextEditingController();
  bool _terms = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _mpinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = strOf(widget.booking, ['id', 'bookingId']);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ApiService.approveEquipmentBooking(
        id,
        termsAccepted: true,
        mpin: _mpinCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(res.isEmpty ? {'id': id, 'status': 'booked'} : res);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message.toLowerCase().contains('mpin') && e.statusCode == 401
              ? trLang(widget.lang, 'Incorrect MPIN — try again.', 'गलत MPIN — फिर कोशिश करें।', 'चुकीचा MPIN — पुन्हा प्रयत्न करा.')
              : e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not accept the request — please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final farmer = strOf(b, ['farmerName', 'customerName'], 'Farmer');
    final machine = strOf(b, ['equipmentName', 'machineName'], '');
    final when = '${strOf(b, ['date'])} ${strOf(b, ['slotName'])}'.trim();
    final canSubmit = !_busy && _terms && (!widget.hasMpin || _mpinCtrl.text.trim().length == 4);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(trLang(widget.lang, 'Accept & Connect Directly', 'स्वीकारें और सीधे जुड़ें', 'स्वीकारा आणि थेट जुळा'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$farmer · $machine${when.isNotEmpty ? ' · $when' : ''}',
                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF475569))),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Text(
                trLang(
                  widget.lang,
                  'Agrovercity only connects farmers and equipment owners. Final price, payment, equipment condition, operator, fuel, transport, safety, damage and disputes are handled directly between both parties. On acceptance, contact details are shared with each other.',
                  'Agrovercity केवल किसानों और उपकरण मालिकों को जोड़ता है। अंतिम मूल्य, भुगतान, उपकरण की स्थिति, ऑपरेटर, ईंधन, परिवहन, सुरक्षा, नुकसान और विवाद दोनों पक्ष सीधे तय करते हैं। स्वीकृति पर संपर्क विवरण साझा होते हैं।',
                  'Agrovercity फक्त शेतकऱ्यांना व यंत्र मालकांना जोडते. अंतिम किंमत, पेमेंट, यंत्राची स्थिती, ऑपरेटर, इंधन, वाहतूक, सुरक्षा, नुकसान व वाद दोन्ही पक्ष थेट ठरवतात. स्वीकृतीनंतर संपर्क माहिती शेअर होते.',
                ),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF92400E), height: 1.4),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _busy ? null : () => setState(() => _terms = !_terms),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _terms,
                    visualDensity: VisualDensity.compact,
                    activeColor: _accent,
                    onChanged: _busy ? null : (v) => setState(() => _terms = v ?? false),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        trLang(widget.lang, 'I have read and accept the direct-connect terms.',
                            'मैंने डायरेक्ट-कनेक्ट शर्तें पढ़ ली हैं और स्वीकार करता/करती हूँ।',
                            'मी डायरेक्ट-कनेक्ट अटी वाचल्या आहेत आणि स्वीकारतो/स्वीकारते.'),
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.hasMpin) ...[
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('approveMpinField'),
                controller: _mpinCtrl,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Enter your MPIN to confirm it\'s you', 'पुष्टि के लिए अपना MPIN दर्ज करें', 'पडताळणीसाठी तुमचा MPIN टाका'),
                  hint: '4-digit MPIN',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
          onPressed: canSubmit ? _submit : null,
          child: Text(_busy
              ? trLang(widget.lang, 'Verifying…', 'सत्यापित हो रहा…', 'पडताळत आहे…')
              : trLang(widget.lang, 'Accept & Show Contact', 'स्वीकारें और संपर्क देखें', 'स्वीकारा आणि संपर्क पहा'),
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
