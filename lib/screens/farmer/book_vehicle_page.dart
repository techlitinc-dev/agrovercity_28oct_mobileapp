// ==========================================================================
// FARMER PAGE (docs/02) — Book Vehicle
// Web parity: /farmer/transport (TransportBookingView.tsx) — three transport
// options (Post a Transport Requirement / Book for a Produce Lot / Request a
// Specific Transporter) + My Transport Trips + My Posted Requirements +
// My Load Templates.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_service.dart';
import '../../utils/transporter_local.dart';
import '../../widgets/rating_dialog.dart';
import '../chat/chat_thread_page.dart';
import 'farmer_page_common.dart';
import 'my_produce_page.dart';
import 'transport_booking_detail_page.dart';

// Verbatim DIRECT_CONNECT_TERMS_TEXT (website src/lib/api/transport.ts).
const String kTransportDirectConnectTerms =
    'Agrovercity only connects farmers and transporters. It does not collect or '
    'guarantee trip payments and is not a party to their transport arrangement. '
    'Fare, payment, loading, cargo condition, delivery, loss, and disputes are '
    'solely between the farmer and transporter. Verify the other party, vehicle, '
    'documents, and commercial terms before proceeding.';

// Web PACKAGING_OPTIONS / TRIP_TABS (TransportBookingView.tsx).
const List<String> kPackagingOptions = ['Gunny Bags', 'Plastic Crates', 'Wooden Boxes', 'Bulk'];

const Map<String, List<String>> _kTripGroups = {
  'ongoing': ['accepted', 'arrivedPickup', 'loading', 'enRoute', 'reachedDestination', 'unloading'],
  'upcoming': ['requested'],
  'previous': ['delivered'],
  'cancelled': ['cancelled'],
};

class BookVehiclePage extends StatefulWidget {
  final String lang;

  /// Optional produce-lot prefill (web `/farmer/transport?open=lot&sourceLotId=…`):
  /// `{id, crop, qty, pickup}` — opens the demand form prefilled.
  final Map<String, dynamic>? sourceLot;

  const BookVehiclePage({super.key, this.lang = 'en', this.sourceLot});

  @override
  State<BookVehiclePage> createState() => _BookVehiclePageState();
}

class _BookVehiclePageState extends State<BookVehiclePage> {
  static const Color _accent = Color(0xFF0369A1);

  bool _loading = true;
  List<Map<String, dynamic>> _catalog = [];
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _templates = [];
  List<Map<String, dynamic>> _myLoads = [];
  // loadId → the vehicle type the farmer actually chose (server stores only
  // "Any" — its vehicle-type registry is broken, gapmodule0).
  Map<String, String> _vehiclePrefs = {};
  List<Map<String, dynamic>> _savedAddrs = [];
  String _tripTab = 'all';
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.sourceLot != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openDemandModal(sourceLot: widget.sourceLot);
      });
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTransportVehicles(),
      ApiService.getTransportBookings(),
      ApiService.getLoadTemplates(),
      ApiService.getMyTransportLoads(),
      ApiService.getSavedAddresses(),
      LoadVehiclePrefStore.load(),
    ]);
    if (!mounted) return;
    setState(() {
      _catalog = results[0] as List<Map<String, dynamic>>;
      _bookings = results[1] as List<Map<String, dynamic>>;
      _templates = results[2] as List<Map<String, dynamic>>;
      _myLoads = results[3] as List<Map<String, dynamic>>;
      _savedAddrs = results[4] as List<Map<String, dynamic>>;
      _vehiclePrefs = results[5] as Map<String, String>;
      _loading = false;
    });
  }

  Future<void> _refreshLoads() async {
    final loads = await ApiService.getMyTransportLoads();
    // The server stores only "Any" (its vehicle-type registry is broken —
    // see the post fallback above); overlay the farmer's real per-load
    // preference saved on this device.
    final prefs = await LoadVehiclePrefStore.load();
    if (mounted) {
      setState(() {
        _myLoads = loads;
        _vehiclePrefs = prefs;
      });
    }
  }

  Future<void> _refreshBookings() async {
    final bookings = await ApiService.getTransportBookings();
    if (mounted) setState(() => _bookings = bookings);
  }

  Future<void> _refreshTemplates() async {
    final templates = await ApiService.getLoadTemplates();
    if (mounted) setState(() => _templates = templates);
  }

  String _inr(num v) {
    final s = v.round().abs().toString();
    if (s.length <= 3) return '₹$s';
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final buf = StringBuffer();
    while (rest.length > 2) {
      buf.write('${rest.substring(0, rest.length - 2)},');
      rest = rest.substring(rest.length - 2);
    }
    return '₹$buf$rest,$last3';
  }

  String _todayIso() => DateTime.now().toIso8601String().substring(0, 10);

  Future<void> _pickDate(BuildContext ctx, void Function(String iso) onPicked,
      {String? initial}) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: ctx,
      initialDate: (initial != null ? DateTime.tryParse(initial) : null) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (d != null) {
      onPicked('${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}');
    }
  }

  Widget _dateField(String lang, String label, String value, void Function(String) onPicked) {
    return Builder(
      builder: (ctx) => InkWell(
        onTap: () => _pickDate(ctx, onPicked, initial: value.isEmpty ? null : value),
        child: InputDecorator(
          decoration: farmerInputDeco(label, icon: Icons.calendar_month_rounded),
          child: Text(
            value.isEmpty ? 'mm/dd/yyyy' : value,
            style: GoogleFonts.inter(
                fontSize: 12,
                color: value.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF0F172A)),
          ),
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
      title: trLang(widget.lang, 'Book Vehicle', 'गाड़ी बुक करें', 'वाहन बुक करा'),
      subtitle: trLang(
        widget.lang,
        'Post a requirement, book for a lot, or request a transporter directly',
        'ज़रूरत पोस्ट करें, लॉट के लिए बुक करें या सीधे ट्रांसपोर्टर से अनुरोध करें',
        'गरज पोस्ट करा, लॉटसाठी बुक करा किंवा थेट ट्रान्सपोर्टरकडे विनंती करा',
      ),
      icon: Icons.local_shipping_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(
                  trLang(widget.lang, 'Loading transport desk…', 'ट्रांसपोर्ट डेस्क लोड हो रहा है…', 'ट्रान्सपोर्ट डेस्क लोड होत आहे…'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _optionCard(
                  Icons.campaign_rounded,
                  trLang(widget.lang, 'Post a Transport Requirement', 'ट्रांसपोर्ट ज़रूरत पोस्ट करें', 'ट्रान्सपोर्ट गरज पोस्ट करा'),
                  trLang(
                    widget.lang,
                    'Tell transporters what you need — eligible ones quote their fare and you accept the best.',
                    'ट्रांसपोर्टर को बताएं क्या चाहिए — योग्य वाले किराया बोलेंगे और आप सबसे अच्छा चुनें।',
                    'ट्रान्सपोर्टरना सांगा काय हवे — पात्र उमेदवार भाडे सांगतील आणि तुम्ही सर्वोत्तम निवडा.',
                  ),
                  () => _openDemandModal(),
                ),
                _optionCard(
                  Icons.agriculture_rounded,
                  trLang(widget.lang, 'Book for a Produce Lot', 'उत्पाद लॉट के लिए बुक करें', 'उत्पादन लॉटसाठी बुक करा'),
                  trLang(
                    widget.lang,
                    'Start from one of your lots — crop, quantity and pickup village are prefilled automatically.',
                    'अपने किसी लॉट से शुरू करें — फसल, मात्रा और पिकअप गांव अपने-आप भर जाते हैं।',
                    'तुमच्या लॉटमधून सुरुवात करा — पीक, प्रमाण व पिकअप गाव आपोआप भरले जाते.',
                  ),
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MyProducePage(lang: widget.lang, pickForTransport: true),
                    ),
                  ),
                ),
                _optionCard(
                  Icons.verified_user_rounded,
                  trLang(widget.lang, 'Request a Specific Transporter', 'खास ट्रांसपोर्टर से अनुरोध', 'विशिष्ट ट्रान्सपोर्टरकडे विनंती'),
                  trLang(
                    widget.lang,
                    'Browse verified vehicles and send a direct request — they accept or decline.',
                    'सत्यापित गाड़ियां देखें और सीधा अनुरोध भेजें — वे स्वीकार या अस्वीकार करेंगे।',
                    'सत्यापित वाहने पहा व थेट विनंती पाठवा — ते स्वीकारतात किंवा नाकारतात.',
                  ),
                  _openDirectorySheet,
                ),
                const SizedBox(height: 14),
                _tripsSection(),
                const SizedBox(height: 14),
                _postedRequirementsSection(),
                const SizedBox(height: 14),
                _templatesSection(),
              ],
            ),
    );
  }

  Widget _optionCard(IconData icon, String title, String subtitle, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFBAE6FD)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F9FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: _accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: GoogleFonts.inter(
                            fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B))),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8), size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: _accent),
              const SizedBox(width: 6),
              Text(title,
                  style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
            ],
          ),
          if (subtitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 22, top: 2),
              child: Text(subtitle,
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
            ),
        ],
      ),
    );
  }

  // ---------------------------- My Transport Trips -------------------------

  Widget _tripsSection() {
    int countFor(String tab) => tab == 'all'
        ? _bookings.length
        : _bookings
            .where((b) => (_kTripGroups[tab] ?? const []).contains(strOf(b, ['status'])))
            .length;
    final chips = <(String, String)>[
      ('all', trLang(widget.lang, 'All', 'सभी', 'सर्व')),
      ('ongoing', trLang(widget.lang, 'Ongoing', 'चल रही', 'सुरू')),
      ('upcoming', trLang(widget.lang, 'Upcoming', 'आगामी', 'आगामी')),
      ('previous', trLang(widget.lang, 'Previous', 'पिछली', 'मागील')),
      ('cancelled', trLang(widget.lang, 'Cancelled', 'रद्द', 'रद्द')),
    ];
    final trips = _tripTab == 'all'
        ? _bookings
        : _bookings
            .where((b) => (_kTripGroups[_tripTab] ?? const []).contains(strOf(b, ['status'])))
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader(
          Icons.local_shipping_rounded,
          '${trLang(widget.lang, 'My Transport Trips', 'मेरी ट्रांसपोर्ट ट्रिप', 'माझ्या ट्रान्सपोर्ट ट्रिप')} (${_bookings.length})',
          '',
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: chips
              .map((c) => _tripPill('${c.$2} (${countFor(c.$1)})', _tripTab == c.$1,
                  () => setState(() => _tripTab = c.$1)))
              .toList(),
        ),
        const SizedBox(height: 10),
        if (trips.isEmpty)
          farmerEmptyState(
            Icons.local_shipping_outlined,
            trLang(widget.lang, 'No trips yet.', 'अभी कोई ट्रिप नहीं।', 'अजून ट्रिप नाहीत.'),
            trLang(
              widget.lang,
              'Post a vehicle demand — a confirmed trip appears here once you accept a transporter.',
              'गाड़ी की ज़रूरत पोस्ट करें — ट्रांसपोर्टर स्वीकारने पर पक्की ट्रिप यहां दिखेगी।',
              'वाहनाची गरज पोस्ट करा — ट्रान्सपोर्टर स्वीकारल्यावर निश्चित ट्रिप येथे दिसेल.',
            ),
            _accent,
          )
        else
          ...trips.map(_tripCard),
      ],
    );
  }

  Widget _tripPill(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _accent : Colors.white,
          border: Border.all(color: selected ? _accent : const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: selected ? Colors.white : const Color(0xFF64748B)),
        ),
      ),
    );
  }

  Widget _tripCard(Map<String, dynamic> b) {
    final id = strOf(b, ['id', '_id']);
    final status = strOf(b, ['status'], 'requested');
    final fare = b['fareRupees'] ?? b['fare'] ?? b['totalFare'];
    final cancellable = !['delivered', 'cancelled'].contains(status);
    return farmerCard(
      borderColor: const Color(0xFFBAE6FD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${strOf(b, ['pickup', 'pickupLocation'], '?')} → ${strOf(b, ['drop', 'dropLocation'], '?')}',
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ),
              farmerStatusChip(status, _accent),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              strOf(b, ['commodity', 'crop']),
              if (b['weightQuintals'] is num) '${b['weightQuintals']} q',
              strOf(b, ['vehicleType']),
              strOf(b, ['date', 'pickupDate']),
              if (fare is num) _inr(fare),
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TransportBookingDetailPage(lang: widget.lang, booking: b),
                  ),
                ).then((_) => _refreshBookings()),
                icon: const Icon(Icons.visibility_outlined, size: 13),
                label: Text(trLang(widget.lang, 'View Details', 'विवरण देखें', 'तपशील पहा')),
                style: _smallOutline(),
              ),
              OutlinedButton.icon(
                onPressed: () => _shareTrip(b),
                icon: const Icon(Icons.share_rounded, size: 13),
                label: Text(trLang(widget.lang, 'Share', 'शेयर', 'शेअर')),
                style: _smallOutline(),
              ),
              OutlinedButton.icon(
                onPressed: _busyId == id ? null : () => _openTransportChat(id, strOf(b, ['transporterName', 'driverName', 'transporter'])),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 13),
                label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
                style: _smallOutline(color: _accent),
              ),
              if (cancellable)
                OutlinedButton.icon(
                  onPressed: _busyId == id ? null : () => _cancelBooking(b),
                  icon: const Icon(Icons.cancel_outlined, size: 13),
                  label: Text(trLang(widget.lang, 'Cancel', 'रद्द करें', 'रद्द करा')),
                  style: _smallOutline(color: const Color(0xFFE11D48)),
                ),
              if (status == 'delivered')
                OutlinedButton.icon(
                  // 2026-12-25: two-way reputation — after the trip completes
                  // the farmer rates the transporter (POST /v1/ratings,
                  // bookingKind 'transport'); the transporter rates the
                  // farmer from their trip detail (rate-farmer).
                  onPressed: _busyId == id ? null : () => _rateTransporter(b),
                  icon: const Icon(Icons.star_rounded, size: 13),
                  label: Text(trLang(widget.lang, 'Rate transporter', 'वाहक को रेट करें', 'वाहकाला रेट करा')),
                  style: _smallOutline(color: const Color(0xFFB45309)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  ButtonStyle _smallOutline({Color color = const Color(0xFF475569)}) {
    return OutlinedButton.styleFrom(
      foregroundColor: color,
      side: const BorderSide(color: Color(0xFFE2E8F0)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    );
  }

  Future<void> _rateTransporter(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', '_id']);
    final name = strOf(b, ['transporterName', 'driverName', 'transporter']);
    setState(() => _busyId = id);
    try {
      final done = await showRatingDialog(
        context,
        lang: widget.lang,
        title: trLang(widget.lang, 'Rate this trip', 'इस ट्रिप को रेट करें', 'या ट्रिपला रेट द्या'),
        subtitle: name.isNotEmpty
            ? trLang(widget.lang, 'How was $name\'s service? One rating per trip.',
                '$name की सेवा कैसी रही? प्रति ट्रिप एक रेटिंग।', '$name ची सेवा कशी होती? प्रति ट्रिप एक रेटिंग.')
            : trLang(widget.lang, 'One rating per trip.', 'प्रति ट्रिप एक रेटिंग।', 'प्रति ट्रिप एक रेटिंग.'),
        onSubmit: (stars, comment) => ApiService.submitRating(
          bookingKind: 'transport',
          bookingId: id,
          stars: stars,
          comment: comment,
          targetRole: null,
        ),
      );
      if (done && mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Thanks! Your rating was recorded.', 'धन्यवाद! आपकी रेटिंग दर्ज हो गई।',
              'धन्यवाद! तुमची रेटिंग नोंदवली गेली.'),
          _accent,
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _cancelBooking(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', '_id']);
    // Server contract: POST /bookings/{id}/cancel requires a reason
    // (RejectBookingRequest.reason, min 3 chars) — ask before calling so the
    // 422 VALIDATION_ERROR path can never fire.
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trLang(widget.lang, 'Cancel booking', 'बुकिंग रद्द करें', 'बुकिंग रद्द करा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 2,
          autofocus: true,
          decoration: farmerInputDeco(
            trLang(widget.lang, 'Reason (e.g. no longer needed)', 'कारण (जैसे ज़रूरत नहीं रही)', 'कारण (उदा. गरज राहिली नाही)'),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(widget.lang, 'Back', 'वापस', 'मागे'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, reasonCtrl.text.trim()),
            child: Text(trLang(widget.lang, 'Cancel booking', 'बुकिंग रद्द करें', 'बुकिंग रद्द करा')),
          ),
        ],
      ),
    );
    if (reason == null) return;
    setState(() => _busyId = id);
    final ok = await ApiService.cancelTransportBooking(id, reason: reason);
    if (!mounted) return;
    setState(() => _busyId = null);
    farmerToast(
      context,
      ok
          ? trLang(widget.lang, 'Booking cancelled.', 'बुकिंग रद्द हुई।', 'बुकिंग रद्द झाली.')
          : trLang(widget.lang, 'Could not cancel the booking — please try again.',
              'बुकिंग रद्द नहीं हुई — कृपया फिर प्रयास करें।', 'बुकिंग रद्द झाली नाही — कृपया पुन्हा प्रयत्न करा.'),
      ok ? _accent : Colors.red.shade700,
    );
    await _refreshBookings();
  }

  Future<void> _shareTrip(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', '_id']);
    try {
      final res = await ApiService.shareTransportBooking(id);
      final token = strOf(res, ['shareToken', 'token']);
      final link = strOf(res, ['url', 'shareUrl'],
          token.isNotEmpty ? 'http://65.20.92.22:5173/track/$token' : '');
      if (!mounted || link.isEmpty) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(trLang(widget.lang, 'Share live trip', 'लाइव ट्रिप शेयर करें', 'लाइव्ह ट्रिप शेअर करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                trLang(
                  widget.lang,
                  'Family members or buyers can view live movement without needing an Agrovercity account.',
                  'परिवार या खरीदार बिना Agrovercity खाते के लाइव चलन देख सकते हैं।',
                  'कुटुंबीय किंवा खरेदीदार Agrovercity खाते शिवाय लाइव्ह हालचाल पाहू शकतात.',
                ),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(link,
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF0F172A))),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Close', 'बंद करें', 'बंद करा'))),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: link));
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  farmerToast(
                      context,
                      trLang(widget.lang, 'Tracking link copied.', 'ट्रैकिंग लिंक कॉपी हुई।',
                          'ट्रॅकिंग लिंक कॉपी झाली.'),
                      _accent);
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 14),
              label: Text(trLang(widget.lang, 'Copy Link', 'लिंक कॉपी करें', 'लिंक कॉपी करा')),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    }
  }

  // ------------------------- My Posted Requirements ------------------------

  Widget _postedRequirementsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader(
          Icons.campaign_rounded,
          '${trLang(widget.lang, 'My Posted Requirements', 'मेरी पोस्ट की ज़रूरतें', 'माझ्या पोस्ट केलेल्या गरजा')} (${_myLoads.length})',
          trLang(
            widget.lang,
            'Transporters with a free vehicle on your pickup date apply with their fare — you accept one and both sides get phone & WhatsApp.',
            'आपकी पिकअप तिथि पर खाली गाड़ी वाले ट्रांसपोर्टर किराये के साथ आवेदन करते हैं — आप एक स्वीकारें और दोनों पक्षों को फोन और WhatsApp मिलता है।',
            'तुमच्या पिकअप तारखेला रिकामे वाहन असलेले ट्रान्सपोर्टर भाड्यासह अर्ज करतात — तुम्ही एक स्वीकारा आणि दोन्ही बाजूंना फोन व WhatsApp मिळतो.',
          ),
        ),
        if (_myLoads.isEmpty)
          farmerEmptyState(
            Icons.campaign_outlined,
            trLang(widget.lang, 'No requirements posted yet — choose one of the transport options above.',
                'अभी कोई ज़रूरत पोस्ट नहीं — ऊपर दिए ट्रांसपोर्ट विकल्पों में से एक चुनें।',
                'अजून गरज पोस्ट केलेली नाही — वरील ट्रान्सपोर्ट पर्यायांपैकी एक निवडा.'),
            '',
            _accent,
          )
        else
          ..._myLoads.map(_loadCard),
      ],
    );
  }

  Widget _loadCard(Map<String, dynamic> load) {
    final id = strOf(load, ['id', '_id']);
    final status = strOf(load, ['status'], 'open');
    final apps = (load['applications'] as List?) ?? (load['bids'] as List?) ?? const [];
    final targetFare = load['targetFare'];
    final open = status == 'open';
    return farmerCard(
      borderColor: const Color(0xFFBAE6FD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${strOf(load, ['pickupLocation'], '?')} → ${strOf(load, ['dropLocation'], '?')}',
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ),
              if (load['urgent'] == true)
                farmerStatusChip(trLang(widget.lang, 'Urgent', 'ज़रूरी', 'तातडीचे'), const Color(0xFFE11D48)),
              const SizedBox(width: 4),
              farmerStatusChip(status, open ? const Color(0xFF15803D) : const Color(0xFF64748B)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              strOf(load, ['crop']),
              if (load['quantityQuintals'] is num) '${load['quantityQuintals']} q',
              strOf(load, ['packaging']),
              _vehiclePrefs[strOf(load, ['id'])] ??
                  strOf(load, ['preferredVehicleType']),
              '${strOf(load, ['pickupDate'])}${strOf(load, ['pickupTime']).isNotEmpty ? ' · ${strOf(load, ['pickupTime'])}' : ''}',
              targetFare is num ? '${trLang(widget.lang, 'Target', 'लक्ष्य', 'उद्दिष्ट')} ${_inr(targetFare)}' : trLang(widget.lang, 'fare negotiated via quotes', 'किराया कोट्स से तय', 'भाडे कोट्सनुसार'),
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
          ),
          if (load['sourceLotId'] != null && strOf(load, ['sourceLotId']).isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              trLang(widget.lang, 'From your produce lot', 'आपके उत्पाद लॉट से', 'तुमच्या उत्पादन लॉटमधून'),
              style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
            ),
          ],
          const SizedBox(height: 8),
          if (apps.isNotEmpty) ...[
            Text(
              '${trLang(widget.lang, 'Applications', 'आवेदन', 'अर्ज')} (${apps.length})',
              style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 5),
            ...apps.whereType<Map>().map((bid) => _bidTile(load, Map<String, dynamic>.from(bid))),
          ] else
            Text(
              trLang(widget.lang, 'Contact unlocked on acceptance', 'स्वीकारने पर संपर्क खुलता है', 'स्वीकारल्यावर संपर्क उघडतो'),
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
            ),
          if (open) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busyId == id ? null : () => _cancelLoad(load),
                icon: const Icon(Icons.cancel_outlined, size: 13),
                label: Text(trLang(widget.lang, 'Cancel requirement', 'ज़रूरत रद्द करें', 'गरज रद्द करा')),
                style: _smallOutline(color: const Color(0xFFE11D48)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bidTile(Map<String, dynamic> load, Map<String, dynamic> bid) {
    final bidId = strOf(bid, ['id', 'bidId', '_id']);
    final name = strOf(bid, ['transporterName', 'name'],
        trLang(widget.lang, 'Transporter', 'ट्रांसपोर्टर', 'ट्रान्सपोर्टर'));
    final fare = bid['quotedFare'] ?? bid['fare'];
    final capacity = bid['vehicleCapacityTonnes'];
    final accepted = strOf(bid, ['status']) == 'accepted';
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: GoogleFonts.inter(
                        fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                Text(
                  [
                    if (fare is num) '${trLang(widget.lang, 'quoted', 'कोट', 'कोट')} ${_inr(fare)}',
                    if (capacity is num) '${capacity}T ${trLang(widget.lang, 'capacity', 'क्षमता', 'क्षमता')}',
                    if (strOf(bid, ['vehicleType']).isNotEmpty) strOf(bid, ['vehicleType']),
                  ].join(' · '),
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                ),
                if (strOf(bid, ['message']).isNotEmpty)
                  Text('“${strOf(bid, ['message'])}”',
                      style: GoogleFonts.inter(
                          fontSize: 10, fontStyle: FontStyle.italic, color: const Color(0xFF64748B))),
              ],
            ),
          ),
          if (accepted)
            farmerStatusChip(trLang(widget.lang, 'Accepted', 'स्वीकृत', 'स्वीकारले'), const Color(0xFF15803D))
          else
            ElevatedButton(
              onPressed: _busyId == bidId
                  ? null
                  : () => _openAcceptTerms(load, bidId),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
              ),
              child: Text(trLang(widget.lang, 'Accept', 'स्वीकारें', 'स्वीकारा')),
            ),
        ],
      ),
    );
  }

  Future<void> _cancelLoad(Map<String, dynamic> load) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          trLang(widget.lang, 'Cancel this transport requirement?', 'यह ट्रांसपोर्ट ज़रूरत रद्द करें?', 'ही ट्रान्सपोर्ट गरज रद्द करायची?'),
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        content: Text(
          trLang(widget.lang, 'Transporters who applied will be notified.',
              'आवेदन करने वाले ट्रांसपोर्टर को सूचित किया जाएगा।', 'अर्ज केलेल्या ट्रान्सपोर्टरला कळवले जाईल.'),
          style: GoogleFonts.inter(fontSize: 12),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Back', 'वापस', 'मागे'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Cancel requirement', 'ज़रूरत रद्द करें', 'गरज रद्द करा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiService.cancelTransportLoad(strOf(load, ['id', '_id']));
      if (mounted) {
        farmerToast(
            context,
            trLang(
                widget.lang,
                'Transport requirement cancelled — applying transporters were notified.',
                'ट्रांसपोर्ट ज़रूरत रद्द — आवेदक ट्रांसपोर्टर को सूचना भेजी गई।',
                'ट्रान्सपोर्ट गरज रद्द — अर्ज करणाऱ्या ट्रान्सपोर्टरना कळवले.'),
            _accent);
      }
      await _refreshLoads();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    }
  }

  // Accept flow: terms checkbox → (MPIN only when the account has one on
  // file, matching the server's accept-bid contract) → accept-bid → contact
  // reveal. 2026-12-25 fixes: (1) the MPIN field rebuilds the dialog on every
  // keystroke so "Accept & unlock contact" actually enables while typing;
  // (2) the MPIN is only shown/required when GET /v1/users/me reports
  // hasMpin — a farmer without an MPIN could never satisfy the old always-on
  // field, so the button was permanently dead (equipment approve-dialog
  // parity).
  void _openAcceptTerms(Map<String, dynamic> load, String bidId) async {
    final hasMpin = await ApiService.getMyHasMpin();
    if (!mounted) return;
    var terms = false;
    final mpinCtrl = TextEditingController();
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final canAccept =
              terms && (!hasMpin || mpinCtrl.text.trim().length >= 4) && !busy;
          return AlertDialog(
          title: Text(trLang(widget.lang, 'Accept application', 'आवेदन स्वीकारें', 'अर्ज स्वीकारा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: () => setDlg(() => terms = !terms),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: Checkbox(
                            value: terms,
                            onChanged: (v) => setDlg(() => terms = v ?? false),
                            activeColor: _accent,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${trLang(widget.lang, 'Direct-connect terms (required).', 'डायरेक्ट-कनेक्ट शर्तें (आवश्यक)।', 'डायरेक्ट-कनेक्ट अटी (आवश्यक).')} $kTransportDirectConnectTerms',
                            style: GoogleFonts.inter(fontSize: 9.5, height: 1.35, color: const Color(0xFF475569)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // 2026-12-25: MPIN only when the account has one on file
                // (server contract); onChanged rebuilds so the accept button
                // enables live while typing.
                if (hasMpin)
                  TextField(
                    controller: mpinCtrl,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 4,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'MPIN', 'एमपिन', 'एमपिन')),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: !canAccept
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        final res = await ApiService.acceptTransportBid(
                          strOf(load, ['id', '_id']),
                          bidId,
                          mpin: hasMpin ? mpinCtrl.text.trim() : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(
                              widget.lang,
                              'Application accepted — phone & WhatsApp unlocked for both sides. Trip created. Agree fare, loading and delivery terms directly with the transporter.',
                              'आवेदन स्वीकृत — दोनों पक्षों के लिए फोन और WhatsApp खुल गए। ट्रिप बन गई। किराया, लोडिंग और डिलीवरी की शर्तें सीधे ट्रांसपोर्टर से तय करें।',
                              'अर्ज स्वीकारला — दोन्ही बाजूंसाठी फोन व WhatsApp उघडले. ट्रिप तयार झाली. भाडे, लोडिंग व डिलिव्हरीच्या अटी थेट ट्रान्सपोर्टरशी ठरवा.',
                            ),
                            _accent,
                          );
                        }
                        await Future.wait([_refreshLoads(), _refreshBookings()]);
                        // Server shape: {booking, load, contactReveal} where
                        // contactReveal = {farmer: {...}, transporter: {...},
                        // revealedAt} — the farmer sees the TRANSPORTER side.
                        final bookingMap = res['booking'];
                        final bookingId = bookingMap is Map
                            ? strOf(Map<String, dynamic>.from(bookingMap), ['id', '_id'])
                            : '';
                        final reveal = res['contactReveal'];
                        if (mounted && reveal is Map) {
                          final r = Map<String, dynamic>.from(reveal);
                          final t = r['transporter'];
                          _showContactReveal(
                            t is Map ? Map<String, dynamic>.from(t) : r,
                            bookingId: bookingId,
                          );
                        }
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) {
                          farmerToast(
                            ctx,
                            e.message.toUpperCase().contains('MPIN')
                                ? trLang(widget.lang, 'Incorrect MPIN — try again.', 'गलत MPIN — फिर प्रयास करें।', 'चुकीचा MPIN — पुन्हा प्रयत्न करा.')
                                : e.message,
                            Colors.red.shade700,
                          );
                        }
                      }
                    },
              child: Text(busy
                  ? trLang(widget.lang, 'Accepting…', 'स्वीकार हो रहा है…', 'स्वीकार होत आहे…')
                  : trLang(widget.lang, 'Accept & unlock contact', 'स्वीकारें और संपर्क खोलें', 'स्वीकारा व संपर्क उघडा')),
            ),
          ],
        );
        },
      ),
    );
  }

  void _showContactReveal(Map<String, dynamic> contact, {String bookingId = '', String transporterName = ''}) {
    final name = strOf(contact, ['fullName', 'name', 'transporterName'],
        trLang(widget.lang, 'Transporter', 'ट्रांसपोर्टर', 'ट्रान्सपोर्टर'));
    final phone = strOf(contact, ['phoneDigits', 'phone']);
    final wa = strOf(contact, ['whatsappDigits', 'whatsapp']);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trLang(widget.lang, 'Phone & WhatsApp unlocked', 'फोन और WhatsApp खुल गए', 'फोन व WhatsApp उघडले'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(name,
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
            const SizedBox(height: 4),
            Text(
              trLang(
                widget.lang,
                'Phone & WhatsApp unlocked for both sides — coordinate the pickup directly. Fare is settled directly with the transporter; Agrovercity holds no payment.',
                'दोनों पक्षों के लिए फोन और WhatsApp खुल गए — पिकअप सीधे तय करें। किराया सीधे ट्रांसपोर्टर को दें; Agrovercity कोई भुगतान नहीं रखता।',
                'दोन्ही बाजूंसाठी फोन व WhatsApp उघडले — पिकअप थेट ठरवा. भाडे थेट ट्रान्सपोर्टरकडे; Agrovercity पैसे ठेवत नाही.',
              ),
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (phone.isNotEmpty)
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                      onPressed: () => _launch('tel:+$phone'),
                      icon: const Icon(Icons.call_rounded, size: 15),
                      label: Text(trLang(widget.lang, 'Call', 'कॉल', 'कॉल')),
                    ),
                  ),
                if (phone.isNotEmpty && wa.isNotEmpty) const SizedBox(width: 8),
                if (wa.isNotEmpty)
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D), foregroundColor: Colors.white),
                      onPressed: () => _launch('https://wa.me/$wa'),
                      icon: const Icon(Icons.chat_rounded, size: 15),
                      label: const Text('WhatsApp'),
                    ),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(widget.lang, 'Done', 'हो गया', 'झाले'))),
          // The server already ensured the booking chat room at acceptance
          // (ensure_transport_room + "Chat unlocked" notification) — surface
          // it right here instead of leaving the farmer hunt for it.
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
            onPressed: bookingId.isEmpty
                ? null
                : () {
                    Navigator.pop(ctx);
                    _openTransportChat(bookingId, transporterName.isNotEmpty ? transporterName : name);
                  },
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
            label: Text(trLang(widget.lang, 'Open chat', 'चैट खोलें', 'चॅट उघडा')),
          ),
        ],
      ),
    );
  }

  /// Opens (or creates) the 1:1 room for a transport booking and pushes the
  /// chat thread. Shared by the contact-reveal dialog and booking cards.
  Future<void> _openTransportChat(String bookingId, String name) async {
    if (bookingId.isEmpty) {
      farmerToast(
        context,
        trLang(widget.lang, 'Chat is unavailable for this booking yet.', 'इस बुकिंग के लिए चैट अभी उपलब्ध नहीं है।', 'या बुकिंगसाठी चॅट अजून उपलब्ध नाही.'),
        Colors.red.shade700,
      );
      return;
    }
    setState(() => _busyId = bookingId);
    try {
      final room = await ApiService.openBookingChatRoom(bookingId, persona: 'farmer');
      if (!mounted) return;
      final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (roomId.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat is unavailable for this booking yet.', 'इस बुकिंग के लिए चैट अभी उपलब्ध नहीं है।', 'या बुकिंगसाठी चॅट अजून उपलब्ध नाही.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(roomId: roomId, title: name, lang: widget.lang, accent: _accent),
        ),
      );
      if (mounted) await _refreshBookings();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _launch(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  // --------------------------- My Load Templates ---------------------------

  Widget _templatesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader(
          Icons.repeat_rounded,
          '${trLang(widget.lang, 'My Load Templates', 'मेरे लोड टेम्पलेट', 'माझे लोड टेम्पलेट')} (${_templates.length})',
          trLang(
            widget.lang,
            'Saved repeat routes — repost one to the transporter board in a single tap.',
            'सहेजे गए दोहराए जाने वाले रूट — एक टैप में ट्रांसपोर्टर बोर्ड पर फिर पोस्ट करें।',
            'जतन केलेले पुनरावृत्त मार्ग — एका टॅपवर ट्रान्सपोर्टर बोर्डवर पुन्हा पोस्ट करा.',
          ),
        ),
        if (_templates.isEmpty)
          farmerEmptyState(
            Icons.repeat_rounded,
            trLang(
                widget.lang,
                'No saved templates yet — repeat routes you save will appear here for one-tap reposting.',
                'अभी कोई सहेजा टेम्पलेट नहीं — आपके सहेजे दोहराए रूट यहां दिखेंगे।',
                'अजून जतन केलेले टेम्पलेट नाहीत — तुमचे जतन केलेले मार्ग येथे दिसतील.'),
            '',
            _accent,
          )
        else
          ..._templates.map(_templateCard),
      ],
    );
  }

  Widget _templateCard(Map<String, dynamic> t) {
    final name = strOf(t, ['name'],
        '${strOf(t, ['pickupLocation'], '?')} → ${strOf(t, ['dropLocation'], '?')}');
    final fare = t['targetFare'] ?? t['fare'];
    return farmerCard(
      borderColor: const Color(0xFFBAE6FD),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name,
              style: GoogleFonts.inter(
                  fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 3),
          Text(
            [
              '${strOf(t, ['pickupLocation'], '?')} → ${strOf(t, ['dropLocation'], '?')}',
              strOf(t, ['crop']),
              if (t['quantityQuintals'] is num) '${t['quantityQuintals']} q',
              if (fare is num) '${trLang(widget.lang, 'Target', 'लक्ष्य', 'उद्दिष्ट')} ${_inr(fare)}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ElevatedButton.icon(
                onPressed: () => _openRepeatModal(t),
                icon: const Icon(Icons.send_rounded, size: 13),
                label: Text(trLang(widget.lang, 'Post Load to Transporters', 'ट्रांसपोर्टर को लोड पोस्ट करें', 'ट्रान्सपोर्टरना लोड पोस्ट करा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _deleteTemplate(t),
                icon: const Icon(Icons.delete_outline_rounded, size: 13),
                label: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
                style: _smallOutline(color: const Color(0xFFE11D48)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openRepeatModal(Map<String, dynamic> t) {
    final id = strOf(t, ['id', '_id']);
    String date = DateTime.now().add(const Duration(days: 1)).toIso8601String().substring(0, 10);
    final fare = t['targetFare'] ?? t['fare'];
    final fareCtrl = TextEditingController(text: fare is num && fare > 0 ? '${fare.round()}' : '');
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(trLang(widget.lang, 'Repeat load template', 'लोड टेम्पलेट दोहराएं', 'लोड टेम्पलेट पुन्हा वापरा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _dateField(widget.lang,
                  trLang(widget.lang, 'New Pickup Date', 'नई पिकअप तिथि', 'नवीन पिकअप तारीख'), date,
                  (iso) => setDlg(() => date = iso)),
              const SizedBox(height: 10),
              TextField(
                controller: fareCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Target Fare (₹, optional override)',
                    'लक्ष्य किराया (₹, वैकल्पिक)', 'उद्दिष्ट भाडे (₹, ऐच्छिक)')),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      final f = double.tryParse(fareCtrl.text);
                      try {
                        await ApiService.repeatLoadTemplate(
                          id,
                          pickupDate: date,
                          targetFare: (f != null && f > 0) ? f : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                              context,
                              trLang(
                                  widget.lang,
                                  'Template repeated — a fresh load was posted to transporters.',
                                  'टेम्पलेट दोहराया गया — ट्रांसपोर्टर को नया लोड पोस्ट हुआ।',
                                  'टेम्पलेट पुन्हा वापरले — ट्रान्सपोर्टरना नवीन लोड पोस्ट झाला.'),
                              _accent);
                        }
                        await Future.wait([_refreshTemplates(), _refreshLoads()]);
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(busy
                  ? trLang(widget.lang, 'Posting Load…', 'लोड पोस्ट हो रहा है…', 'लोड पोस्ट होत आहे…')
                  : trLang(widget.lang, 'Post Load to Transporters', 'ट्रांसपोर्टर को लोड पोस्ट करें', 'ट्रान्सपोर्टरना लोड पोस्ट करा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteTemplate(Map<String, dynamic> t) async {
    final name = strOf(t, ['name'], strOf(t, ['pickupLocation'], 'template'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          trLang(widget.lang, 'Delete template "$name"?', 'टेम्पलेट "$name" हटाएं?', 'टेम्पलेट "$name" हटवायचे?'),
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiService.deleteLoadTemplate(strOf(t, ['id', '_id']));
      if (mounted) {
        farmerToast(
            context,
            trLang(widget.lang, 'Template deleted.', 'टेम्पलेट हटाया गया।', 'टेम्पलेट हटवले.'),
            _accent);
      }
      await _refreshTemplates();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    }
  }

  // --------------------- Post a Transport Requirement ----------------------

  void _openDemandModal({Map<String, dynamic>? sourceLot}) {
    final pickupCtrl = TextEditingController(text: strOf(sourceLot ?? {}, ['pickup']));
    final dropCtrl = TextEditingController();
    final cropCtrl = TextEditingController(text: strOf(sourceLot ?? {}, ['crop']));
    final qtyCtrl = TextEditingController(
        text: (sourceLot?['qty'] is num && (sourceLot?['qty'] as num) > 0)
            ? '${sourceLot!['qty']}'
            : '');
    String packaging = 'Gunny Bags';
    String vehicleType = '';
    String pickupDate = _todayIso();
    String pickupTime = '06:00';
    final fareCtrl = TextEditingController();
    var urgent = false;
    final notesCtrl = TextEditingController();
    var terms = false;
    var posting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final qty = double.tryParse(qtyCtrl.text) ?? 0;
          final requiredTonnes = qty * 0.1;
          Map<String, dynamic>? vehicleEntry;
          if (vehicleType.isNotEmpty && vehicleType != 'Any') {
            for (final v in _catalog) {
              if (strOf(v, ['type', 'vehicleType']) == vehicleType) {
                vehicleEntry = v;
                break;
              }
            }
          }
          final capacity = vehicleEntry?['capacityTonnes'];
          final dateValid = pickupDate.compareTo(_todayIso()) >= 0;
          // Server enforces crop + positive quantity (CROP_REQUIRED /
          // QUANTITY_REQUIRED) even though swagger marks them optional.
          final valid = pickupCtrl.text.trim().isNotEmpty &&
              dropCtrl.text.trim().isNotEmpty &&
              cropCtrl.text.trim().isNotEmpty &&
              qty > 0 &&
              pickupDate.isNotEmpty &&
              dateValid &&
              terms;
          final lotLabel = sourceLot != null
              ? '${strOf(sourceLot, ['crop'], trLang(widget.lang, 'Produce lot', 'उत्पाद लॉट', 'उत्पादन लॉट'))}'
                  '${(sourceLot['qty'] is num && (sourceLot['qty'] as num) > 0) ? ' (${sourceLot['qty']} q)' : ''}'
              : '';

          return AlertDialog(
            title: Text(
              sourceLot != null
                  ? trLang(widget.lang, 'Book Transport for Produce Lot', 'उत्पाद लॉट के लिए ट्रांसपोर्ट बुक करें', 'उत्पादन लॉटसाठी ट्रान्सपोर्ट बुक करा')
                  : trLang(widget.lang, 'Post a Transport Requirement', 'ट्रांसपोर्ट ज़रूरत पोस्ट करें', 'ट्रान्सपोर्ट गरज पोस्ट करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    trLang(
                      widget.lang,
                      'Transporters with a free vehicle on your pickup date will apply with their fare. You accept one — then phone & WhatsApp are shared.',
                      'आपकी पिकअप तिथि पर खाली गाड़ी वाले ट्रांसपोर्टर किराये के साथ आवेदन करेंगे। आप एक स्वीकारें — फिर फोन और WhatsApp साझा होते हैं।',
                      'तुमच्या पिकअप तारखेला रिकामे वाहन असलेले ट्रान्सपोर्टर भाड्यासह अर्ज करतील. तुम्ही एक स्वीकारा — मग फोन व WhatsApp शेअर होतात.',
                    ),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                  if (lotLabel.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${trLang(widget.lang, 'From lot', 'लॉट से', 'लॉटमधून')}: $lotLabel',
                        style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                      ),
                    ),
                  ],
                  if (_savedAddrs.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: null,
                      isExpanded: true,
                      decoration: farmerInputDeco(
                          trLang(widget.lang, 'Pickup from saved address', 'सहेजे पते से पिकअप', 'जतन केलेल्या पत्त्यावरून पिकअप'),
                          icon: Icons.bookmark_outline_rounded),
                      hint: Text(
                          trLang(widget.lang, 'Select a saved address…', 'सहेजा पता चुनें…', 'जतन केलेला पत्ता निवडा…'),
                          style: const TextStyle(fontSize: 12)),
                      items: [
                        for (var i = 0; i < _savedAddrs.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              [
                                strOf(_savedAddrs[i], ['label', 'name']),
                                strOf(_savedAddrs[i], ['line1', 'address', 'village']),
                              ].where((e) => e.isNotEmpty).join(' — '),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                      onChanged: (i) {
                        if (i == null) return;
                        final a = _savedAddrs[i];
                        setDlg(() {
                          pickupCtrl.text = [
                            strOf(a, ['line1', 'address']),
                            strOf(a, ['village']),
                            strOf(a, ['district']),
                          ].where((e) => e.isNotEmpty).join(', ');
                        });
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: pickupCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Pickup Location *', 'पिकअप स्थान *', 'पिकअप ठिकाण *'),
                        icon: Icons.my_location_rounded),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: dropCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Drop Location *', 'ड्रॉप स्थान *', 'ड्रॉप ठिकाण *'),
                        icon: Icons.location_on_outlined),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cropCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Crop / Commodity *', 'फसल / वस्तु *', 'पीक / वस्तू *'),
                        icon: Icons.grass_rounded),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Quantity (q) *', 'मात्रा (क्विंटल) *', 'प्रमाण (क्विंटल) *')),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: packaging,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Packaging', 'पैकेजिंग', 'पॅकेजिंग')),
                    items: kPackagingOptions
                        .map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 12))))
                        .toList(),
                    onChanged: (v) => setDlg(() => packaging = v ?? 'Gunny Bags'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: vehicleType,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Preferred Vehicle', 'पसंदीदा गाड़ी', 'पसंत वाहन')),
                    items: [
                      DropdownMenuItem(
                          value: '',
                          child: Text(
                              _catalog.isEmpty
                                  ? trLang(widget.lang, 'No vehicle types on the rate card', 'रेट कार्ड पर कोई गाड़ी नहीं', 'रेट कार्डवर वाहने नाहीत')
                                  : trLang(widget.lang, 'Any suitable vehicle', 'कोई भी उपयुक्त गाड़ी', 'कोणतेही योग्य वाहन'),
                              style: const TextStyle(fontSize: 12))),
                      for (final v in _catalog)
                        DropdownMenuItem(
                          value: strOf(v, ['type', 'vehicleType']),
                          child: Text(
                            '${strOf(v, ['type', 'vehicleType'])}${v['capacityTonnes'] is num ? ' · ${v['capacityTonnes']}T' : ''}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                    onChanged: (v) => setDlg(() => vehicleType = v ?? ''),
                  ),
                  if (vehicleEntry != null && capacity is num)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        requiredTonnes <= capacity + 1e-9
                            ? '${strOf(vehicleEntry, ['type', 'vehicleType'])} · ${capacity}T ${trLang(widget.lang, 'capacity — fits this load in one trip', 'क्षमता — यह लोड एक ट्रिप में हो जाएगा', 'क्षमता — हा लोड एका ट्रिपमध्ये मावेल')}'
                            : '${strOf(vehicleEntry, ['type', 'vehicleType'])} · ${capacity}T ${trLang(widget.lang, 'capacity', 'क्षमता', 'क्षमता')} — ${trLang(widget.lang, 'too small for ${requiredTonnes.toStringAsFixed(2)}T (multi-trip is not supported)', '${requiredTonnes.toStringAsFixed(2)}T के लिए छोटी (मल्टी-ट्रिप समर्थित नहीं)', '${requiredTonnes.toStringAsFixed(2)}T साठी लहान (मल्टी-ट्रिप समर्थित नाही)')}',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: requiredTonnes <= capacity + 1e-9 ? FontWeight.normal : FontWeight.bold,
                          color: requiredTonnes <= capacity + 1e-9 ? const Color(0xFF94A3B8) : const Color(0xFFE11D48),
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  _dateField(widget.lang, trLang(widget.lang, 'Pickup Date *', 'पिकअप तिथि *', 'पिकअप तारीख *'),
                      pickupDate, (iso) => setDlg(() => pickupDate = iso)),
                  if (!dateValid)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        trLang(widget.lang, 'Pickup date must be today or later', 'पिकअप तिथि आज या बाद की होनी चाहिए', 'पिकअप तारीख आज किंवा नंतरची असावी'),
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFFE11D48)),
                      ),
                    ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final t = await showTimePicker(
                          context: ctx, initialTime: const TimeOfDay(hour: 6, minute: 0));
                      if (t != null) {
                        setDlg(() => pickupTime =
                            '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                      }
                    },
                    child: InputDecorator(
                      decoration: farmerInputDeco(trLang(widget.lang, 'Pickup Time', 'पिकअप समय', 'पिकअप वेळ'),
                          icon: Icons.schedule_rounded),
                      child: Text(pickupTime, style: GoogleFonts.inter(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: fareCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(
                        trLang(widget.lang, 'Target Fare (₹, optional)', 'लक्ष्य किराया (₹, वैकल्पिक)', 'उद्दिष्ट भाडे (₹, ऐच्छिक)')),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(trLang(widget.lang, 'Urgent', 'ज़रूरी', 'तातडीचे'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold)),
                    subtitle: Text(
                        trLang(widget.lang, 'Pin to the top of the transporter board',
                            'ट्रांसपोर्टर बोर्ड में सबसे ऊपर पिन करें', 'ट्रान्सपोर्टर बोर्डवर सर्वांत वर पिन करा'),
                        style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
                    value: urgent,
                    activeThumbColor: _accent,
                    onChanged: (v) => setDlg(() => urgent = v),
                  ),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Notes for transporters (optional)', 'ट्रांसपोर्टर के लिए नोट्स (वैकल्पिक)', 'ट्रान्सपोर्टरसाठी टिपा (ऐच्छिक)'),
                      hint: trLang(
                          widget.lang,
                          'Loading help needed, tarpaulin required, covered vehicle, weighbridge slip…',
                          'लोडिंग में मदद, तिरपाल, कवर्ड गाड़ी, वेब्रिज स्लिप…',
                          'लोडिंग मदत, तिरपाळ, कव्हर्ड वाहन, वेजब्रिज स्लिप…'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => setDlg(() => terms = !terms),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: Checkbox(
                              value: terms,
                              onChanged: (v) => setDlg(() => terms = v ?? false),
                              activeColor: _accent,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                  text: '${trLang(widget.lang, 'Direct-connect terms (required).', 'डायरेक्ट-कनेक्ट शर्तें (आवश्यक)।', 'डायरेक्ट-कनेक्ट अटी (आवश्यक).')} ',
                                  style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                                ),
                                TextSpan(
                                  text: kTransportDirectConnectTerms,
                                  style: GoogleFonts.inter(fontSize: 9.5, height: 1.35, color: const Color(0xFF475569)),
                                ),
                              ]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${qty > 0 ? '$qty q' : trLang(widget.lang, 'Quantity open', 'मात्रा खुली', 'प्रमाण खुले')}'
                    ' • pickup $pickupDate $pickupTime'
                    '${(double.tryParse(fareCtrl.text) ?? 0) > 0 ? ' • ${trLang(widget.lang, 'target', 'लक्ष्य', 'उद्दिष्ट')} ${_inr(double.parse(fareCtrl.text))}' : ' • ${trLang(widget.lang, 'fare negotiated via quotes', 'किराया कोट्स से तय', 'भाडे कोट्सनुसार')}'}',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: (!valid || posting)
                        ? null
                        : () async {
                            setDlg(() => posting = true);
                            try {
                              // 2026-12-24: the server's load vehicle-type
                              // registry is broken — POST /v1/transport/loads
                              // accepts ONLY "Any"/"" and 400s
                              // UNKNOWN_VEHICLE_TYPE for every real type
                              // (live-probed). Post the farmer's real choice
                              // first; on that exact refusal retry as "Any"
                              // and keep the true preference device-locally
                              // so the card still shows what was asked for.
                              Future<Map<String, dynamic>> postLoad(String type) =>
                                  ApiService.createTransportLoad(
                                pickupLocation: pickupCtrl.text.trim(),
                                dropLocation: dropCtrl.text.trim(),
                                crop: cropCtrl.text.trim(),
                                quantityQuintals: qty > 0 ? qty : null,
                                packaging: packaging,
                                preferredVehicleType: type,
                                pickupDate: pickupDate,
                                pickupTime: pickupTime,
                                targetFare: (double.tryParse(fareCtrl.text) ?? 0) > 0
                                    ? double.parse(fareCtrl.text)
                                    : null,
                                notes: notesCtrl.text.trim(),
                                urgent: urgent,
                                sourceLotId: strOf(sourceLot ?? {}, ['id']),
                              );
                              try {
                                await postLoad(vehicleType);
                              } on ApiException catch (e) {
                                if (e.code != 'UNKNOWN_VEHICLE_TYPE') rethrow;
                                final created = await postLoad('Any');
                                await LoadVehiclePrefStore.put(
                                    strOf(created, ['id']), vehicleType);
                                if (mounted) {
                                  farmerToast(
                                    context,
                                    trLang(
                                      widget.lang,
                                      'Posted as "Any vehicle" — the server rejected "${vehicleType == 'Any' ? 'your type' : vehicleType}". Your preference is saved on this device.',
                                      '"Any vehicle" के रूप में पोस्ट हुआ — सर्वर ने "$vehicleType" अस्वीकार किया। आपकी पसंद इस डिवाइस पर सहेजी गई है।',
                                      '"Any vehicle" म्हणून पोस्ट झाले — सर्वरने "$vehicleType" नाकारले. तुमची पसंत या डिवाइसवर जतन केली आहे.',
                                    ),
                                    const Color(0xFFB45309),
                                  );
                                }
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                farmerToast(
                                  context,
                                  trLang(
                                    widget.lang,
                                    'Vehicle demand posted — transporters with a free vehicle on the pickup date will apply.',
                                    'गाड़ी की ज़रूरत पोस्ट हुई — पिकअप तिथि पर खाली गाड़ी वाले ट्रांसपोर्टर आवेदन करेंगे।',
                                    'वाहनाची गरज पोस्ट झाली — पिकअप तारखेला रिकामे वाहन असलेले ट्रान्सपोर्टर अर्ज करतील.',
                                  ),
                                  _accent,
                                );
                              }
                              await _refreshLoads();
                            } on ApiException catch (e) {
                              setDlg(() => posting = false);
                              if (ctx.mounted) {
                                farmerToast(
                                  ctx,
                                  e.message.toUpperCase().contains('KYC')
                                      ? trLang(
                                          widget.lang,
                                          'Complete your identity verification (KYC) to post a transport requirement — see Profile.',
                                          'ट्रांसपोर्ट ज़रूरत पोस्ट करने के लिए पहचान सत्यापन (KYC) पूरा करें — प्रोफ़ाइल देखें।',
                                          'ट्रान्सपोर्ट गरज पोस्ट करण्यासाठी ओळख पडताळणी (KYC) पूर्ण करा — प्रोफाइल पहा.',
                                        )
                                      : e.message,
                                  Colors.red.shade700,
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.send_rounded, size: 15),
                    label: Text(posting
                        ? trLang(widget.lang, 'Posting…', 'पोस्ट हो रहा है…', 'पोस्ट होत आहे…')
                        : trLang(widget.lang, 'Post Requirement to Transporters', 'ट्रांसपोर्टर को ज़रूरत पोस्ट करें', 'ट्रान्सपोर्टरना गरज पोस्ट करा')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // --------------------- Request a Specific Transporter --------------------

  Future<void> _openDirectorySheet() async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _DirectorySheet(
        lang: widget.lang,
        onRequested: () async {
          await _refreshBookings();
        },
      ),
    );
  }
}

/// Bottom sheet: verified transporter directory + direct request form
/// (web "Request a Specific Transporter").
class _DirectorySheet extends StatefulWidget {
  final String lang;
  final Future<void> Function() onRequested;
  const _DirectorySheet({required this.lang, required this.onRequested});

  @override
  State<_DirectorySheet> createState() => _DirectorySheetState();
}

class _DirectorySheetState extends State<_DirectorySheet> {
  static const Color _accent = Color(0xFF0369A1);
  bool _loading = true;
  List<Map<String, dynamic>> _directory = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await ApiService.getTransportDirectory();
    if (!mounted) return;
    setState(() {
      _directory = rows;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              trLang(widget.lang, 'Request a Specific Transporter', 'खास ट्रांसपोर्टर से अनुरोध', 'विशिष्ट ट्रान्सपोर्टरकडे विनंती'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
            ),
            const SizedBox(height: 4),
            Text(
              trLang(
                widget.lang,
                'Verified vehicles from the fleet catalog. Contact details unlock only after the transporter accepts your request.',
                'फ़्लीट कैटलॉग से सत्यापित गाड़ियां। ट्रांसपोर्टर के स्वीकारने के बाद ही संपर्क खुलता है।',
                'फ्लीट कॅटलॉगमधील सत्यापित वाहने. ट्रान्सपोर्टर स्वीकारल्यावरच संपर्क उघडतो.',
              ),
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            if (_loading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: Center(
                  child: Text(
                    trLang(widget.lang, 'Loading verified vehicles…', 'सत्यापित गाड़ियां लोड हो रही हैं…', 'सत्यापित वाहने लोड होत आहेत…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                  ),
                ),
              )
            else if (_directory.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  trLang(
                    widget.lang,
                    'No verified transporter vehicles available right now — try posting a requirement instead.',
                    'अभी कोई सत्यापित ट्रांसपोर्टर गाड़ी उपलब्ध नहीं — इसके बजाय ज़रूरत पोस्ट करें।',
                    'सध्या सत्यापित ट्रान्सपोर्टर वाहने उपलब्ध नाहीत — त्याऐवजी गरज पोस्ट करा.',
                  ),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF94A3B8)),
                ),
              )
            else
              ..._directory.map((v) {
                final name = strOf(v, ['vehicleName', 'name', 'vehicleType'],
                    trLang(widget.lang, 'Vehicle', 'गाड़ी', 'वाहन'));
                final owner = strOf(v, ['ownerName', 'transporterName'],
                    trLang(widget.lang, 'Transporter', 'ट्रांसपोर्टर', 'ट्रान्सपोर्टर'));
                return farmerCard(
                  borderColor: const Color(0xFFBAE6FD),
                  child: Row(
                    children: [
                      const Icon(Icons.local_shipping_rounded, color: _accent, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(name,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                          fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                                ),
                                if (v['verified'] == true || v['ownerVerified'] == true) ...[
                                  const SizedBox(width: 5),
                                  const Icon(Icons.verified_rounded, size: 13, color: Color(0xFF0369A1)),
                                ],
                              ],
                            ),
                            Text(
                              [
                                owner,
                                strOf(v, ['regNo']),
                                if (v['capacityTonnes'] is num) '${v['capacityTonnes']}T',
                                strOf(v, ['district', 'location']),
                              ].where((e) => e.isNotEmpty).join(' · '),
                              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                            ),
                            // 2026-12-25: public transporter reputation when
                            // the directory carries it (ratingAvg/average +
                            // count keys).
                            if (numOf(v, ['ratingAvg', 'average', 'averageRating']) != null &&
                                (numOf(v, ['ratingCount', 'reviewsCount', 'count']) ?? 0) > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Row(
                                  children: [
                                    const Icon(Icons.star_rounded, size: 12, color: Color(0xFFF59E0B)),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${numOf(v, ['ratingAvg', 'average', 'averageRating'])!.toStringAsFixed(1)} (${numOf(v, ['ratingCount', 'reviewsCount', 'count'])})',
                                      style: GoogleFonts.inter(
                                          fontSize: 10, fontWeight: FontWeight.w700, color: const Color(0xFFB45309)),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => _openDirectRequest(v),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                        ),
                        child: Text(trLang(widget.lang, 'Request', 'अनुरोध', 'विनंती')),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  void _openDirectRequest(Map<String, dynamic> vehicle) {
    final lang = widget.lang;
    final pickupCtrl = TextEditingController();
    final dropCtrl = TextEditingController();
    String date = DateTime.now().toIso8601String().substring(0, 10);
    String time = '06:00';
    final commodityCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var terms = false;
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final valid = pickupCtrl.text.trim().isNotEmpty &&
              dropCtrl.text.trim().isNotEmpty &&
              date.isNotEmpty &&
              terms;
          final regNo = strOf(vehicle, ['regNo']);
          final cap = vehicle['capacityTonnes'];
          return AlertDialog(
            title: Text(
              '${trLang(lang, 'Request', 'अनुरोध', 'विनंती')} · ${strOf(vehicle, ['vehicleName', 'name', 'vehicleType'], trLang(lang, 'Vehicle', 'गाड़ी', 'वाहन'))}',
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${regNo.isNotEmpty ? '$regNo • ' : ''}${cap is num ? '${cap}T capacity. ' : ''}${trLang(lang, 'The transporter accepts or declines — contacts unlock only after confirmation.', 'ट्रांसपोर्टर स्वीकार या अस्वीकार करता है — संपर्क पुष्टि के बाद ही खुलता है।', 'ट्रान्सपोर्टर स्वीकारतो किंवा नाकारतो — संपर्क निश्चितीनंतरच उघडतो.')}',
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pickupCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(lang, 'Pickup Location *', 'पिकअप स्थान *', 'पिकअप ठिकाण *')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: dropCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(lang, 'Drop Location *', 'ड्रॉप स्थान *', 'ड्रॉप ठिकाण *')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: commodityCtrl,
                    decoration: farmerInputDeco(trLang(lang, 'Crop / Commodity', 'फसल / वस्तु', 'पीक / वस्तू')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: farmerInputDeco(trLang(lang, 'Quantity (q)', 'मात्रा (क्विंटल)', 'प्रमाण (क्विंटल)')),
                  ),
                  const SizedBox(height: 10),
                  Builder(
                    builder: (inner) => InkWell(
                      onTap: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(
                            context: inner,
                            initialDate: now,
                            firstDate: now,
                            lastDate: DateTime(now.year + 2));
                        if (d != null) {
                          setDlg(() => date =
                              '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                        }
                      },
                      child: InputDecorator(
                        decoration: farmerInputDeco(trLang(lang, 'Pickup Date *', 'पिकअप तिथि *', 'पिकअप तारीख *'),
                            icon: Icons.calendar_month_rounded),
                        child: Text(date, style: GoogleFonts.inter(fontSize: 12)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final t = await showTimePicker(
                          context: ctx, initialTime: const TimeOfDay(hour: 6, minute: 0));
                      if (t != null) {
                        setDlg(() => time =
                            '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                      }
                    },
                    child: InputDecorator(
                      decoration: farmerInputDeco(trLang(lang, 'Pickup Time', 'पिकअप समय', 'पिकअप वेळ'),
                          icon: Icons.schedule_rounded),
                      child: Text(time, style: GoogleFonts.inter(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: farmerInputDeco(trLang(lang, 'Notes (optional)', 'नोट्स (वैकल्पिक)', 'टिपा (ऐच्छिक)')),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => setDlg(() => terms = !terms),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: Checkbox(
                              value: terms,
                              onChanged: (v) => setDlg(() => terms = v ?? false),
                              activeColor: _accent,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${trLang(lang, 'Direct-connect terms (required).', 'डायरेक्ट-कनेक्ट शर्तें (आवश्यक)।', 'डायरेक्ट-कनेक्ट अटी (आवश्यक).')} $kTransportDirectConnectTerms',
                              style: GoogleFonts.inter(fontSize: 9.5, height: 1.35, color: const Color(0xFF475569)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा'))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                onPressed: (!valid || busy)
                    ? null
                    : () async {
                        setDlg(() => busy = true);
                        try {
                          await ApiService.createTransportBooking(
                            vehicleType: strOf(vehicle, ['vehicleType', 'type'], 'Tata Ace'),
                            distanceKm: 50,
                            pickup: pickupCtrl.text.trim(),
                            drop: dropCtrl.text.trim(),
                            date: date,
                            pickupTime: '${date}T$time:00',
                            commodity: commodityCtrl.text.trim(),
                            weightQuintals: double.tryParse(qtyCtrl.text),
                            notes: notesCtrl.text.trim(),
                            transporterId: strOf(vehicle, ['ownerId', 'transporterId']),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) Navigator.pop(context); // close the sheet
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(
                                lang,
                                'Direct request sent — the transporter will accept or decline. Contact details unlock only after confirmation.',
                                'सीधा अनुरोध भेजा गया — ट्रांसपोर्टर स्वीकार या अस्वीकार करेगा। संपर्क पुष्टि के बाद ही खुलेगा।',
                                'थेट विनंती पाठवली — ट्रान्सपोर्टर स्वीकारतो किंवा नाकारतो. संपर्क निश्चितीनंतरच उघडेल.',
                              ),
                              _accent,
                            );
                          }
                          await widget.onRequested();
                        } on ApiException catch (e) {
                          setDlg(() => busy = false);
                          if (ctx.mounted) {
                            farmerToast(
                              ctx,
                              e.message.toUpperCase().contains('KYC')
                                  ? trLang(
                                      lang,
                                      'Complete your identity verification (KYC) to send a direct request — see Profile.',
                                      'सीधा अनुरोध भेजने के लिए पहचान सत्यापन (KYC) पूरा करें — प्रोफ़ाइल देखें।',
                                      'थेट विनंती पाठवण्यासाठी ओळख पडताळणी (KYC) पूर्ण करा — प्रोफाइल पहा.',
                                    )
                                  : e.message,
                              Colors.red.shade700,
                            );
                          }
                        }
                      },
                child: Text(busy
                    ? trLang(lang, 'Sending…', 'भेजा जा रहा है…', 'पाठवत आहे…')
                    : trLang(lang, 'Send Direct Request', 'सीधा अनुरोध भेजें', 'थेट विनंती पाठवा')),
              ),
            ],
          );
        },
      ),
    );
  }
}
