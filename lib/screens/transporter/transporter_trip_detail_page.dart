// ==========================================================================
// TRANSPORTER PAGE (docs/06) — Trip Detail
// Web parity: /transporter/trips/:id — booking summary, status timeline,
// driver assignment, digital bilty, trip P&L (expenses), POD OTP entry
// (4-digit, MPIN-style) and delivery confirmation.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/rating_dialog.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';

class TransporterTripDetailPage extends StatefulWidget {
  final String bookingId;
  final String lang;

  /// 0 = detail & actions, 1 = bilty, 2 = trip P&L.
  final int initialTab;
  const TransporterTripDetailPage({
    super.key,
    required this.bookingId,
    this.lang = 'en',
    this.initialTab = 0,
  });

  @override
  State<TransporterTripDetailPage> createState() => _TransporterTripDetailPageState();
}

class _TransporterTripDetailPageState extends State<TransporterTripDetailPage> {
  static const Color _accent = Color(0xFF0288D1);

  late int _tab;
  bool _loading = true;
  Map<String, dynamic> _booking = {};
  Map<String, dynamic> _bilty = {};
  List<Map<String, dynamic>> _expenses = [];
  List<Map<String, dynamic>> _drivers = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTransportBooking(widget.bookingId),
      ApiService.getTransportBilty(widget.bookingId),
      ApiService.getTransportExpenses(widget.bookingId),
      ApiService.getTransportDrivers(),
    ]);
    if (!mounted) return;
    setState(() {
      _booking = results[0] as Map<String, dynamic>;
      _bilty = results[1] as Map<String, dynamic>;
      _expenses = results[2] as List<Map<String, dynamic>>;
      _drivers = results[3] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  String get _status => strOf(_booking, ['status'], 'accepted').toLowerCase();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0277BD), Color(0xFF0288D1), Color(0xFF039BE5)],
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
                      child: const Icon(Icons.alt_route_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trLang(widget.lang, 'Trip Detail', 'ट्रिप विवरण', 'ट्रिप तपशील'),
                            style: GoogleFonts.inter(
                                fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                          Text(
                            widget.bookingId.toUpperCase(),
                            style: GoogleFonts.inter(
                                fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (_status.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _status.replaceAll('_', ' '),
                          style: GoogleFonts.inter(
                              fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
          ),
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Detail', 'विवरण', 'तपशील'),
              trLang(widget.lang, 'Bilty', 'बिल्टी', 'बिल्टी'),
              trLang(widget.lang, 'Trip P&L', 'ट्रिप P&L', 'ट्रिप P&L'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                    child: switch (_tab) {
                      0 => _buildDetail(),
                      1 => _buildBilty(),
                      _ => _buildPnl(),
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 0 — DETAIL & ACTIONS
  // ==========================================
  Widget _buildDetail() {
    final pickup = strOf(_booking, ['pickup', 'pickupLocation', 'from'], '—');
    final drop = strOf(_booking, ['drop', 'dropLocation', 'to'], '—');
    final date = strOf(_booking, ['date', 'pickupDate']);
    final time = strOf(_booking, ['pickupTime']);
    final fare = numOf(_booking, ['fareRupees', 'agreedFare', 'fare', 'quotedFare']);
    final farmer = strOf(_booking, ['farmerName', 'farmer', 'customerName', 'bookedBy']);
    final phone = strOf(_booking, ['farmerPhone', 'customerPhone', 'contactPhone']);
    final commodity = strOf(_booking, ['commodity'], '—');
    final weight = numOf(_booking, ['weightQuintals']);
    final vehicleType = strOf(_booking, ['vehicleType']);
    final driverName = strOf(_booking, ['driverName']);
    final driverPhone = strOf(_booking, ['driverPhone']);

    return Column(
      children: [
        farmerCard(
          borderColor: _accent.withValues(alpha: 0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _routeRow(pickup, drop),
              const Divider(height: 18),
              _kvRow(trLang(widget.lang, 'Commodity', 'माल', 'माल'), '$commodity${weight != null ? ' · ${weight.toStringAsFixed(weight % 1 == 0 ? 0 : 1)} q' : ''}'),
              if (vehicleType.isNotEmpty)
                _kvRow(trLang(widget.lang, 'Vehicle', 'वाहन', 'वाहन'), vehicleType),
              if (date.isNotEmpty)
                _kvRow(trLang(widget.lang, 'Pickup', 'पिकअप', 'पिकअप'), '$date${time.isNotEmpty ? ' · $time' : ''}'),
              if (farmer.isNotEmpty)
                _kvRow(trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी'), farmer),
              if (phone.isNotEmpty)
                _kvRow(trLang(widget.lang, 'Contact', 'संपर्क', 'संपर्क'), phone),
              if (driverName.isNotEmpty)
                _kvRow(trLang(widget.lang, 'Driver', 'ड्राइवर', 'चालक'), '$driverName${driverPhone.isNotEmpty ? ' · $driverPhone' : ''}'),
              const Divider(height: 18),
              Row(
                children: [
                  Text(
                    trLang(widget.lang, 'Fare', 'किराया', 'भाडे'),
                    style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
                  ),
                  const Spacer(),
                  Text(
                    fare != null ? '₹${fare.round()}' : '—',
                    style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: _accent),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        ..._buildActions(),
      ],
    );
  }

  List<Widget> _buildActions() {
    final actions = <Widget>[];
    final active = _status == 'accepted' || _status == 'assigned';

    // Farmer ↔ transporter room exists once the farmer confirmed the bid —
    // keep a chat entry on the trip at every live stage.
    if (_status != 'cancelled') {
      actions.add(_actionButton(
        icon: Icons.chat_bubble_outline_rounded,
        label: trLang(widget.lang, 'Chat with farmer', 'किसान से चैट', 'शेतकऱ्याशी चॅट'),
        onTap: _chatWithFarmer,
      ));
    }

    if (active) {
      actions.add(_actionButton(
        icon: Icons.person_add_alt_rounded,
        label: trLang(widget.lang, 'Assign driver', 'ड्राइवर नियुक्त करें', 'चालक नेमून द्या'),
        onTap: _showAssignDriver,
      ));
      actions.add(_actionButton(
        icon: Icons.pin_outlined,
        label: trLang(widget.lang, 'Get POD OTP', 'POD OTP पाएं', 'POD OTP मिळवा'),
        onTap: _showPodOtp,
      ));
      actions.add(_actionButton(
        icon: Icons.verified_outlined,
        filled: true,
        label: trLang(widget.lang, 'Verify POD & confirm delivery', 'POD सत्यापित करें व डिलीवरी पक्की करें',
            'POD तपासा व डिलिव्हरी निश्चित करा'),
        onTap: _showVerifyPod,
      ));
    } else if (_status == 'in_transit' || _status == 'picked_up' || _status == 'on_the_way') {
      actions.add(_actionButton(
        icon: Icons.pin_outlined,
        label: trLang(widget.lang, 'Get POD OTP', 'POD OTP पाएं', 'POD OTP मिळवा'),
        onTap: _showPodOtp,
      ));
      actions.add(_actionButton(
        icon: Icons.verified_outlined,
        filled: true,
        label: trLang(widget.lang, 'Verify POD & confirm delivery', 'POD सत्यापित करें व डिलीवरी पक्की करें',
            'POD तपासा व डिलिव्हरी निश्चित करा'),
        onTap: _showVerifyPod,
      ));
    } else if (_status == 'delivered') {
      actions.add(farmerCard(
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF047857), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                trLang(widget.lang, 'Delivered — trip completed.', 'डिलीवर्ड — ट्रिप पूरी हुई।',
                    'डिलिव्हर — ट्रिप पूर्ण झाली.'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF047857)),
              ),
            ),
          ],
        ),
      ));
      // 2026-12-25: Porter-style two-way reputation (FT-3) — the transporter
      // rates the farmer/shipper after POD; the aggregate lands on the
      // farmer's doc. The farmer rates the transporter from Book Vehicle.
      actions.add(_actionButton(
        icon: Icons.star_rounded,
        label: trLang(widget.lang, 'Rate farmer', 'किसान को रेट करें', 'शेतकऱ्याला रेट द्या'),
        onTap: _rateFarmer,
      ));
    }
    return actions;
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool filled = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: filled ? _accent : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: _busy ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: filled ? _accent : _accent.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: filled ? Colors.white : _accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: filled ? Colors.white : const Color(0xFF01579B),
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: filled ? Colors.white70 : _accent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _chatWithFarmer() async {
    final farmer = strOf(_booking, ['farmerName', 'farmer', 'shipperName'],
        trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी'));
    setState(() => _busy = true);
    try {
      final room = await ApiService.openBookingChatRoom(widget.bookingId, persona: 'transporter');
      if (!mounted) return;
      final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (roomId.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat is unavailable for this booking yet.', 'इस बुकिंग के लिए चैट अभी उपलब्ध नहीं है।',
              'या बुकिंगसाठी चॅट अजून उपलब्ध नाही.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(roomId: roomId, title: farmer, lang: widget.lang, accent: _accent),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rateFarmer() async {
    final farmer = strOf(_booking, ['farmerName', 'farmer', 'shipperName']);
    try {
      final done = await showRatingDialog(
        context,
        lang: widget.lang,
        title: trLang(widget.lang, 'Rate the farmer', 'किसान को रेट करें', 'शेतकऱ्याला रेट द्या'),
        subtitle: farmer.isNotEmpty
            ? trLang(widget.lang, 'How was the dealing with $farmer? One rating per trip.',
                '$farmer से सौदा कैसा रहा? प्रति ट्रिप एक रेटिंग।', '$farmer सोबत व्यवहार कसा होता? प्रति ट्रिप एक रेटिंग.')
            : trLang(widget.lang, 'One rating per trip.', 'प्रति ट्रिप एक रेटिंग।', 'प्रति ट्रिप एक रेटिंग.'),
        onSubmit: (stars, comment) =>
            ApiService.rateTransportFarmer(widget.bookingId, stars: stars, comment: comment),
      );
      if (done && mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Thanks! Your rating was recorded.', 'धन्यवाद! आपकी रेटिंग दर्ज हो गई।',
              'धन्यवाद! तुमची रेटिंग नोंदवली गेली.'),
          _accent,
        );
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    }
  }

  Widget _routeRow(String pickup, String drop) {
    return Row(
      children: [
        Column(
          children: [
            Container(width: 10, height: 10, decoration: const BoxDecoration(color: _accent, shape: BoxShape.circle)),
            Container(width: 2, height: 26, color: _accent.withValues(alpha: 0.4)),
            Container(width: 10, height: 10, decoration: const BoxDecoration(color: Color(0xFF047857), shape: BoxShape.circle)),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(pickup, style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 12),
              Text(drop, style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kvRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(k, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
          ),
          Expanded(
            child: Text(v, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 1 — BILTY
  // ==========================================
  Widget _buildBilty() {
    if (_bilty.isEmpty) {
      return farmerEmptyState(
        Icons.receipt_long_outlined,
        trLang(widget.lang, 'Bilty not generated yet', 'बिल्टी अभी नहीं बनी', 'बिल्टी अजून तयार नाही'),
        trLang(widget.lang, 'The digital consignment note is created once the booking is confirmed.',
            'बुकिंग पक्की होते ही डिजिटल बिल्टी बनती है।', 'बुकिंग निश्चित झाल्यावर डिजिटल बिल्टी तयार होते.'),
        _accent,
      );
    }
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded, color: _accent, size: 18),
              const SizedBox(width: 8),
              Text(
                trLang(widget.lang, 'Digital Bilty (Consignment Note)', 'डिजिटल बिल्टी (कन्साइनमेंट नोट)',
                    'डिजिटल बिल्टी (कन्साइनमेंट नोट)'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              ),
            ],
          ),
          const Divider(height: 18),
          ..._bilty.entries.where((e) => e.value != null && e.value.toString().isNotEmpty).map(
                (e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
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
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 2 — TRIP P&L (expenses)
  // ==========================================
  Widget _buildPnl() {
    final fare = numOf(_booking, ['fareRupees', 'agreedFare', 'fare', 'quotedFare']) ?? 0;
    final totalExp = _expenses.fold<num>(0, (sum, e) => sum + (numOf(e, ['amount']) ?? 0));
    final net = fare - totalExp;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        farmerCard(
          borderColor: _accent.withValues(alpha: 0.25),
          child: Column(
            children: [
              _moneyRow(trLang(widget.lang, 'Trip fare', 'ट्रिप किराया', 'ट्रिप भाडे'), fare, const Color(0xFF047857)),
              const Divider(height: 14),
              _moneyRow(trLang(widget.lang, 'Expenses', 'खर्च', 'खर्च'), -totalExp, const Color(0xFFB45309)),
              const Divider(height: 14),
              _moneyRow(trLang(widget.lang, 'Net profit', 'शुद्ध लाभ', 'निव्वळ नफा'), net,
                  net >= 0 ? const Color(0xFF047857) : const Color(0xFFB91C1C)),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _busy ? null : _showAddExpense,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text(trLang(widget.lang, 'Add expense', 'खर्च जोड़ें', 'खर्च जोडा'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ),
        if (_expenses.isEmpty)
          farmerEmptyState(
            Icons.receipt_outlined,
            trLang(widget.lang, 'No expenses recorded', 'कोई खर्च दर्ज नहीं',
                'कोणताही खर्च नोंदलेला नाही'),
            trLang(widget.lang, 'Diesel, toll, loading — add them to track trip profit.',
                'डीजल, टोल, लोडिंग — ट्रिप लाभ देखने के लिए जोड़ें।', 'डिझेल, टोल, लोडिंग — ट्रिप नफा पाहण्यासाठी जोडा.'),
            _accent,
          )
        else
          ..._expenses.map((e) => farmerCard(
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE1F5FE),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.receipt_rounded, color: _accent, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strOf(e, ['category'], '—'),
                            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                          ),
                          if (strOf(e, ['notes']).isNotEmpty)
                            Text(
                              strOf(e, ['notes']),
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    Text(
                      '₹${(numOf(e, ['amount']) ?? 0).round()}',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFFB45309)),
                    ),
                  ],
                ),
              )),
      ],
    );
  }

  Widget _moneyRow(String label, num amount, Color color) {
    return Row(
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B))),
        const Spacer(),
        Text(
          '${amount < 0 ? '−' : ''}₹${amount.abs().round()}',
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: color),
        ),
      ],
    );
  }

  void _showAddExpense() {
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var category = trLang(widget.lang, 'Diesel', 'डीजल', 'डिझेल');
    var busy = false;
    String? error;
    final categories = [
      trLang(widget.lang, 'Diesel', 'डीजल', 'डिझेल'),
      trLang(widget.lang, 'Toll', 'टोल', 'टोल'),
      trLang(widget.lang, 'Loading', 'लोडिंग', 'लोडिंग'),
      trLang(widget.lang, 'Repairs', 'मरम्मत', 'दुरुस्ती'),
      trLang(widget.lang, 'Other', 'अन्य', 'इतर'),
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Add trip expense', 'ट्रिप खर्च जोड़ें', 'ट्रिप खर्च जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: farmerInputDeco(trLang(widget.lang, 'Category', 'श्रेणी', 'श्रेणी')),
                items: categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c, style: GoogleFonts.inter(fontSize: 12))))
                    .toList(),
                onChanged: (v) => category = v ?? category,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Amount (₹)', 'राशि (₹)', 'रक्कम (₹)'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Notes (optional)', 'टिप्पणी (वैकल्पिक)', 'टीप (ऐच्छिक)')),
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
                        await ApiService.addTransportExpense(widget.bookingId, {
                          'category': category,
                          'amount': amount,
                          if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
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

  // ==========================================
  // DRIVER ASSIGNMENT
  // ==========================================
  void _showAssignDriver() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Assign driver', 'ड्राइवर नियुक्त करें', 'चालक नेमून द्या'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_drivers.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(trLang(widget.lang, 'Fleet drivers:', 'फ़्लीट ड्राइवर:', 'फ्लीट चालक:'),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
                ),
                const SizedBox(height: 6),
                ..._drivers.take(4).map((d) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.badge_outlined, size: 18, color: _accent),
                      title: Text(strOf(d, ['name'], '—'),
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      subtitle: strOf(d, ['phone']).isNotEmpty
                          ? Text(strOf(d, ['phone']), style: GoogleFonts.inter(fontSize: 11))
                          : null,
                      onTap: busy
                          ? null
                          : () async {
                              setDlg(() => busy = true);
                              try {
                                await ApiService.assignTransportDriver(
                                    widget.bookingId, strOf(d, ['name']), strOf(d, ['phone']));
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  farmerToast(
                                    context,
                                    trLang(widget.lang, 'Driver assigned.', 'ड्राइवर नियुक्त हुआ।',
                                        'चालक नेमून दिला.'),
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
                    )),
                const Divider(height: 12),
              ],
              TextField(
                controller: nameCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Driver name', 'ड्राइवर का नाम', 'चालकाचे नाव'),
                    icon: Icons.badge_outlined),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: farmerInputDeco(trLang(widget.lang, 'Driver phone', 'ड्राइवर फ़ोन', 'चालक फोन'),
                    icon: Icons.phone_outlined),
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
                      if (nameCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the driver name.', 'ड्राइवर का नाम दर्ज करें।', 'चालकाचे नाव टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.assignTransportDriver(
                            widget.bookingId, nameCtrl.text.trim(), phoneCtrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Driver assigned.', 'ड्राइवर नियुक्त हुआ।', 'चालक नेमून दिला.'),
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
              child: Text(trLang(widget.lang, 'Assign', 'नियुक्त करें', 'नेमून द्या')),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // POD OTP (MPIN-style 4-digit entry)
  // ==========================================
  void _showPodOtp() async {
    setState(() => _busy = true);
    try {
      final otp = await ApiService.getTransportPodOtp(widget.bookingId);
      if (!mounted) return;
      final code = strOf(otp, ['otp', 'code', 'podOtp']);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'POD OTP', 'POD OTP', 'POD OTP'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                trLang(
                  widget.lang,
                  'Share this OTP with the receiver to confirm delivery:',
                  'डिलीवरी पक्की करने के लिए यह OTP ग्राहक को दें:',
                  'डिलिव्हरी निश्चित करण्यासाठी हा OTP ग्राहकाला द्या:',
                ),
                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F5FE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _accent.withValues(alpha: 0.4)),
                ),
                child: Text(
                  code.isEmpty ? '—' : code,
                  style: GoogleFonts.inter(fontSize: 26, fontWeight: FontWeight.w800, color: _accent, letterSpacing: 6),
                ),
              ),
            ],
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
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showVerifyPod() {
    final otpCtrl = TextEditingController();
    final receiverCtrl = TextEditingController();
    var busy = false;
    String? error;
    var obscure = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Verify POD & confirm delivery', 'POD सत्यापित करें व डिलीवरी पक्की करें',
                'POD तपासा व डिलिव्हरी निश्चित करा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: otpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: obscure,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 8, color: _accent),
                decoration: farmerInputDeco(trLang(widget.lang, '4-digit POD OTP', '4-अंकों का POD OTP', '4-अंकी POD OTP')).copyWith(
                  counterText: '',
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 18, color: _accent),
                    onPressed: () => setDlg(() => obscure = !obscure),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: receiverCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Receiver name (optional)', 'प्राप्तकर्ता का नाम (वैकल्पिक)',
                      'प्राप्तकर्त्याचे नाव (ऐच्छिक)'),
                  icon: Icons.person_outline_rounded,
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
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF047857), foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (otpCtrl.text.trim().length != 4) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the 4-digit OTP.', '4-अंकों का OTP दर्ज करें।', '4-अंकी OTP टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'otp': otpCtrl.text.trim()};
                        if (receiverCtrl.text.trim().isNotEmpty) {
                          payload['receiverName'] = receiverCtrl.text.trim();
                        }
                        await ApiService.verifyTransportPodOtp(widget.bookingId, payload);
                        await ApiService.confirmTransportDelivery(widget.bookingId);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Delivery confirmed — trip closed.',
                                'डिलीवरी पक्की — ट्रिप पूरी।', 'डिलिव्हरी निश्चित — ट्रिप पूर्ण.'),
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
              child: Text(trLang(widget.lang, 'Confirm', 'पक्का करें', 'निश्चित करा')),
            ),
          ],
        ),
      ),
    );
  }
}
