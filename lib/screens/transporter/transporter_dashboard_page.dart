// ==========================================================================
// TRANSPORTER PAGE (docs/06) — Dashboard cockpit
// Web parity: /transporter (TransporterHome) — 4 tabs: Load Board (Auction)
// (stats row · Trip Calendar — Next 7 Days · Fare Estimate · Fare Trends ·
// Live Freight Load Board), Active Trips (My Trips & Bookings), Bilty
// Generator (delivered trips only), Trip P&L (Trips Completed / Gross
// Revenue / Platform Commission / Est. Net Profit + Completed Trips — Fare
// Record). Stats are computed client-side from the bookings list — the web
// does the same because /v1/transport/analytics is 402 on the free plan.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'transporter_trip_detail_page.dart';
import 'vehicles_drivers_page.dart';

class TransporterDashboardPage extends StatefulWidget {
  final String lang;
  const TransporterDashboardPage({super.key, this.lang = 'en'});

  @override
  State<TransporterDashboardPage> createState() => _TransporterDashboardPageState();
}

class _TransporterDashboardPageState extends State<TransporterDashboardPage> {
  static const Color _accent = Color(0xFF0288D1);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _loads = [];
  List<Map<String, dynamic>> _myBids = [];
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _vehicles = [];
  List<Map<String, dynamic>> _catalog = [];
  Map<String, dynamic> _fareTrends = {};
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTransportLoads(),
      ApiService.getTransportMyBids(),
      ApiService.getTransportBookings(),
      ApiService.getMyTransportVehicles(),
      ApiService.getTransportVehicleCatalog(),
      ApiService.getTransportFareTrends(),
    ]);
    if (!mounted) return;
    setState(() {
      _loads = results[0] as List<Map<String, dynamic>>;
      _myBids = results[1] as List<Map<String, dynamic>>;
      _bookings = results[2] as List<Map<String, dynamic>>;
      _vehicles = results[3] as List<Map<String, dynamic>>;
      _catalog = results[4] as List<Map<String, dynamic>>;
      _fareTrends = results[5] as Map<String, dynamic>;
      _loading = false;
    });
  }

  bool _isActiveTrip(Map<String, dynamic> b) {
    final s = strOf(b, ['status']).toLowerCase();
    return s == 'accepted' || s == 'in_transit' || s == 'assigned' ||
        s == 'picked_up' || s == 'on_the_way';
  }

  bool _isCompletedTrip(Map<String, dynamic> b) {
    final s = strOf(b, ['status']).toLowerCase();
    return s == 'delivered' || s == 'completed';
  }

  List<Map<String, dynamic>> get _trips =>
      _bookings.where(_isActiveTrip).toList();

  List<Map<String, dynamic>> get _completedTrips =>
      _bookings.where(_isCompletedTrip).toList();

  num _bookingFare(Map<String, dynamic> b) =>
      numOf(b, ['fareRupees', 'agreedFare', 'fare', 'quotedFare']) ?? 0;

  // ==========================================
  // TRIP CALENDAR — NEXT 7 DAYS
  // ==========================================
  List<Map<String, dynamic>> get _calendarTrips {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(const Duration(days: 7));
    return _bookings.where((b) {
      final raw = strOf(b, ['pickupDate', 'date', 'scheduledDate']);
      if (raw.isEmpty) return false;
      final d = DateTime.tryParse(raw);
      if (d == null) return false;
      final day = DateTime(d.year, d.month, d.day);
      return !day.isBefore(today) && !day.isAfter(limit);
    }).toList()
      ..sort((a, b) => strOf(a, ['pickupDate', 'date']).compareTo(strOf(b, ['pickupDate', 'date'])));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Load Board (Auction)', 'लोड बोर्ड (नीलामी)',
                  'लोड बोर्ड (लिलाव)'),
              trLang(widget.lang, 'Active Trips', 'सक्रिय ट्रिप्स', 'सक्रिय ट्रिप्स'),
              trLang(widget.lang, 'Bilty Generator', 'बिल्टी जेनरेटर', 'बिल्टी जनरेटर'),
              trLang(widget.lang, 'Trip P&L', 'ट्रिप P&L', 'ट्रिप P&L'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : switch (_tab) {
                        0 => _buildLoadBoardTab(),
                        1 => _buildActiveTrips(),
                        2 => _buildBilty(),
                        _ => _buildTripPnl(),
                      },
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
                child: const Icon(Icons.speed_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Dashboard', 'डैशबोर्ड', 'डॅशबोर्ड'),
                      style: GoogleFonts.inter(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      trLang(widget.lang, 'Load Board (Auction) · Active Trips · Bilty Generator · Trip P&L',
                          'लोड बोर्ड (नीलामी) · सक्रिय ट्रिप्स · बिल्टी जेनरेटर · ट्रिप P&L',
                          'लोड बोर्ड (लिलाव) · सक्रिय ट्रिप्स · बिल्टी जनरेटर · ट्रिप P&L'),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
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
                    FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
                    const SizedBox(width: 8),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF00E676),
                        shape: BoxShape.circle,
                      ),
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

  // ==========================================
  // TAB 0 — LOAD BOARD (AUCTION)
  // ==========================================
  Widget _buildLoadBoardTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatsRow(),
        const SizedBox(height: 12),
        _buildTripCalendar(),
        const SizedBox(height: 12),
        _buildFareEstimate(),
        const SizedBox(height: 12),
        _buildFareTrends(),
        const SizedBox(height: 14),
        Text(
          trLang(widget.lang, 'Live Freight Load Board (Auction Bids)',
              'लाइव फ्रेट लोड बोर्ड (नीलामी बोलियाँ)', 'लाइव्ह फ्रेट लोड बोर्ड (लिलाव बोली)'),
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
        ),
        const SizedBox(height: 8),
        ..._buildLoadBoardList(),
      ],
    );
  }

  Widget _buildStatsRow() {
    final gross = _completedTrips.fold<num>(0, (sum, b) => sum + _bookingFare(b));
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        children: [
          Row(
            children: [
              _plStat(trLang(widget.lang, 'Trips Completed', 'पूर्ण ट्रिप्स', 'पूर्ण झालेल्या ट्रिप्स'),
                  '${_completedTrips.length}', const Color(0xFF1E293B)),
              _plStat(trLang(widget.lang, 'Gross Revenue', 'सकल आय', 'एकूण उत्पन्न'),
                  '₹${gross.round()}', const Color(0xFF047857)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _plStat(trLang(widget.lang, 'Platform Commission', 'प्लेटफ़ॉर्म कमीशन', 'प्लॅटफॉर्म कमिशन'),
                  '₹0', const Color(0xFF1E293B)),
              _plStat(trLang(widget.lang, 'Est. Net Profit', 'अनुमानित शुद्ध लाभ', 'अंदाजे निव्वळ नफा'),
                  '₹${gross.round()}', const Color(0xFF0288D1)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _plStat(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          Text(value,
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildTripCalendar() {
    final trips = _calendarTrips;
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_outlined, size: 15, color: _accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  trLang(widget.lang, 'Trip Calendar — Next 7 Days', 'ट्रिप कैलेंडर — अगले 7 दिन',
                      'ट्रिप कॅलेंडर — पुढील 7 दिवस'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => TransporterVehiclesPage(lang: widget.lang)),
                ).then((_) => _load()),
                child: Text(
                  trLang(widget.lang, 'Renew in Fleet →', 'फ्लीट में नवीकरण करें →', 'फ्लीटमध्ये नवीकरण करा →'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: _accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (trips.isEmpty)
            Text(
              trLang(widget.lang, 'No trips scheduled', 'कोई ट्रिप निर्धारित नहीं',
                  'कोणतीही ट्रिप नियोजित नाही'),
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
            )
          else
            for (final t in trips)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(Icons.local_shipping_outlined, size: 14, color: _accent.withValues(alpha: 0.7)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${strOf(t, ['pickup', 'pickupLocation', 'from'], '—')} ➔ ${strOf(t, ['drop', 'dropLocation', 'to'], '—')}',
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      strOf(t, ['pickupDate', 'date', 'scheduledDate']),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildFareEstimate() {
    return _FareEstimateCard(
      accent: _accent,
      lang: widget.lang,
      catalog: _catalog,
      busyId: _busyId,
    );
  }

  Widget _buildFareTrends() {
    final sample = numOf(_fareTrends, ['sampleSize']) ?? 0;
    final overall = _fareTrends['overall'] is Map
        ? Map<String, dynamic>.from(_fareTrends['overall'] as Map)
        : <String, dynamic>{};
    final hasData = sample > 0 && numOf(overall, ['count']) != null;
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.trending_up_rounded, size: 15, color: _accent),
              const SizedBox(width: 6),
              Text(
                trLang(widget.lang, 'Fare Trends', 'किराया रुझान', 'भाडे ट्रेंड'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!hasData)
            Text(
              trLang(widget.lang, 'No fare trend data for your routes yet.',
                  'आपके मार्गों के लिए अभी कोई किराया रुझान डेटा नहीं।',
                  'तुमच्या मार्गांसाठी अजून कोणतेही भाडे ट्रेंड डेटा नाही.'),
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
            )
          else ...[
            Row(
              children: [
                _plStat(trLang(widget.lang, 'Samples', 'नमूने', 'नमुने'), '$sample', _accent),
                _plStat(
                    trLang(widget.lang, 'Avg/km', 'औसत/किमी', 'सरासरी/किमी'),
                    '₹${((numOf(overall, ['avgPerKmPaisa']) ?? 0) / 100).round()}',
                    const Color(0xFF047857)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${trLang(widget.lang, 'Range', 'रेंज', 'रेंज')}: ₹${((numOf(overall, ['minPerKmPaisa']) ?? 0) / 100).round()}–₹${((numOf(overall, ['maxPerKmPaisa']) ?? 0) / 100).round()} /km',
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildLoadBoardList() {
    return [
      if (_myBids.isNotEmpty) ...[
        for (final bid in _myBids) _buildMyBidCard(bid),
        const SizedBox(height: 4),
      ],
      if (_loads.isEmpty)
        farmerEmptyState(
          Icons.local_shipping_outlined,
          trLang(widget.lang, 'No loads on the board', 'बोर्ड पर कोई लोड नहीं',
              'बोर्डवर कोणताही लोड नाही'),
          trLang(
            widget.lang,
            'New transport requirements from farmers will appear here for bidding.',
            'किसानों की नई परिवहन माँगें बोली के लिए यहाँ दिखेंगी।',
            'शेतकऱ्यांच्या नवीन वाहतूक मागण्या बोलीसाठी येथे दिसतील.',
          ),
          _accent,
        )
      else
        ..._loads.map((load) => _buildLoadCard(load)),
    ];
  }

  Widget _buildLoadCard(Map<String, dynamic> load) {
    final id = strOf(load, ['id', 'loadId']);
    final pickup = strOf(load, ['pickup', 'pickupLocation', 'from', 'origin']);
    final drop = strOf(load, ['drop', 'dropLocation', 'to', 'destination']);
    final commodity = strOf(load, ['commodity', 'crop', 'material'], '—');
    final weight = numOf(load, ['weightQuintals', 'quantityQuintals', 'weightQ']);
    final date = strOf(load, ['pickupDate', 'date', 'neededBy']);
    final target = numOf(load, ['targetFareRupees', 'targetFare', 'fareRupees']);
    final distance = numOf(load, ['distanceKm', 'distance']);
    final myBid = _myBids.where((b) => strOf(b, ['loadId', 'load_id']) == id).toList();

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$pickup ➔ $drop',
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (myBid.isNotEmpty)
                farmerStatusChip(
                  trLang(widget.lang, 'Bid placed', 'बोली लगी', 'बोली लागली'),
                  const Color(0xFF047857),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _miniChip(Icons.inventory_2_outlined, commodity),
              if (weight != null) _miniChip(Icons.scale_rounded, '${weight.toStringAsFixed(weight % 1 == 0 ? 0 : 1)} q'),
              if (date.isNotEmpty) _miniChip(Icons.event_rounded, date),
              if (distance != null) _miniChip(Icons.route_rounded, '${distance.round()} km'),
              if (target != null) _miniChip(Icons.currency_rupee_rounded, '₹${target.round()}'),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onPressed: _busyId == id ? null : () => _showBidDialog(load),
              icon: const Icon(Icons.gavel_rounded, size: 16),
              label: Text(
                trLang(widget.lang, 'Bid Now', 'बोली लगाएँ', 'बोली टाका'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMyBidCard(Map<String, dynamic> bid) {
    final loadId = strOf(bid, ['loadId', 'load_id']);
    final bidId = strOf(bid, ['bidId', 'id']);
    final fare = numOf(bid, ['quotedFare', 'fare']);
    final status = strOf(bid, ['status'], 'placed').toLowerCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.local_shipping_outlined, size: 16, color: _accent.withValues(alpha: 0.7)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${trLang(widget.lang, 'Load', 'लोड', 'लोड')} ${loadId.length > 8 ? loadId.substring(0, 8).toUpperCase() : loadId.toUpperCase()}'
                  '${fare != null ? ' · ₹${fare.round()}' : ''}',
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                ),
                Text(
                  status,
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          if (status != 'withdrawn' && status != 'accepted')
            TextButton(
              onPressed: _busyId == bidId
                  ? null
                  : () => _act(bidId, () => ApiService.withdrawTransportBid(loadId, bidId),
                      trLang(widget.lang, 'Bid withdrawn.', 'बोली वापस ली गई।', 'बोली मागे घेतली.')),
              child: Text(
                trLang(widget.lang, 'Withdraw', 'वापस लें', 'मागे घ्या'),
                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.red.shade600),
              ),
            ),
        ],
      ),
    );
  }

  Widget _miniChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE1F5FE),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _accent),
          const SizedBox(width: 4),
          Text(text,
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF01579B))),
        ],
      ),
    );
  }

  void _showBidDialog(Map<String, dynamic> load) {
    final id = strOf(load, ['id', 'loadId']);
    final fareCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String? vehicleId;
    var busy = false;
    String? error;
    final vehicleNames = _vehicles.map((v) {
      final reg = strOf(v, ['registrationNo', 'registrationNumber']);
      final type = strOf(v, ['vehicleType', 'type'], 'Vehicle');
      return (strOf(v, ['id', 'vehicleId']), '$type · $reg');
    }).toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Bid on load', 'लोड पर बोली', 'लोडवर बोली'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: fareCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Your Quoted Fare (₹)', 'आपका बोला गया किराया (₹)', 'तुमचे भाडे (₹)'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              if (vehicleNames.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: vehicleId,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Vehicle (must be free on the pickup date)', 'वाहन (पिकअप तिथि पर मुक्त होना चाहिए)',
                        'वाहन (पिकअप तारखेला मोकळे असावे)'),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(trLang(widget.lang, 'No vehicle selected', 'कोई वाहन नहीं', 'वाहन निवडले नाही'),
                          style: GoogleFonts.inter(fontSize: 12)),
                    ),
                    ...vehicleNames.map((v) => DropdownMenuItem(value: v.$1, child: Text(v.$2, style: GoogleFonts.inter(fontSize: 12)))),
                  ],
                  onChanged: (v) => vehicleId = v,
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Note to farmer (optional)', 'किसान के लिए नोट (वैकल्पिक)', 'शेतकऱ्यासाठी टीप (ऐच्छिक)'),
                  hint: trLang(widget.lang, 'ETA, loading help…', 'ETA, लोडिंग सहायता…', 'ETA, लोडिंग मदत…'),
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
                      final fare = num.tryParse(fareCtrl.text.trim());
                      if (fare == null || fare <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter a valid fare.', 'मान्य किराया दर्ज करें।', 'वैध भाडे टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'quotedFare': fare,
                          'termsAccepted': true,
                        };
                        if (vehicleId != null && vehicleId!.isNotEmpty) payload['vehicleId'] = vehicleId;
                        if (notesCtrl.text.trim().isNotEmpty) payload['notes'] = notesCtrl.text.trim();
                        await ApiService.bidOnTransportLoad(id, payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Application sent to the farmer', 'किसान को आवेदन भेजा गया',
                                'शेतकऱ्यास अर्ज पाठवला'),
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
              child: Text(trLang(widget.lang, 'Place bid', 'बोली लगाएं', 'बोली टाका')),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 1 — ACTIVE TRIPS (My Trips & Bookings)
  // ==========================================
  Widget _buildActiveTrips() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          trLang(widget.lang, 'My Trips & Bookings', 'मेरी ट्रिप्स और बुकिंग्स', 'माझ्या ट्रिप्स व बुकिंग्ज'),
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
        ),
        const SizedBox(height: 8),
        if (_trips.isEmpty)
          farmerEmptyState(
            Icons.alt_route_rounded,
            trLang(widget.lang, 'No active trips', 'कोई सक्रिय ट्रिप नहीं', 'कोणतीही सक्रिय ट्रिप नाही'),
            trLang(
              widget.lang,
              'Accepted bookings appear here with trip management actions.',
              'स्वीकृत बुकिंग यहाँ ट्रिप प्रबंधन क्रियाओं के साथ दिखेगी।',
              'स्वीकृत बुकिंग येथे ट्रिप व्यवस्थापन कृतींसह दिसेल.',
            ),
            _accent,
          )
        else
          for (final trip in _trips) _buildTripCard(trip),
      ],
    );
  }

  Widget _buildTripCard(Map<String, dynamic> trip) {
    final id = strOf(trip, ['id', 'bookingId']);
    final pickup = strOf(trip, ['pickup', 'pickupLocation', 'from']);
    final drop = strOf(trip, ['drop', 'dropLocation', 'to']);
    final status = strOf(trip, ['status'], 'accepted');
    final farmer = strOf(trip, ['farmerName', 'farmer', 'customerName', 'bookedBy']);
    final fare = numOf(trip, ['fareRupees', 'agreedFare', 'fare', 'quotedFare']);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: InkWell(
        onTap: () => _openTripDetail(trip),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('$pickup ➔ $drop',
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                farmerStatusChip(status.replaceAll('_', ' '), _statusColor(status)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (farmer.isNotEmpty) _miniChip(Icons.person_outline_rounded, farmer),
                if (fare != null) _miniChip(Icons.currency_rupee_rounded, '₹${fare.round()}'),
                _miniChip(Icons.tag_rounded, id.length > 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase()),
              ],
            ),
            const SizedBox(height: 10),
            _buildTimeline(status),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                trLang(widget.lang, 'Open Trip', 'ट्रिप खोलें', 'ट्रिप उघडा'),
                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeline(String status) {
    const steps = ['accepted', 'in_transit', 'delivered'];
    final normalized = status.toLowerCase();
    final currentIndex = normalized == 'delivered'
        ? 3
        : (normalized == 'in_transit' || normalized == 'picked_up' || normalized == 'on_the_way')
            ? 2
            : 1;
    final labels = [
      trLang(widget.lang, 'Accepted', 'स्वीकृत', 'स्वीकारले'),
      trLang(widget.lang, 'In Transit', 'रास्ते में', 'मार्गावर'),
      trLang(widget.lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'),
    ];
    return Row(
      children: List.generate(steps.length * 2 - 1, (i) {
        if (i.isOdd) {
          final done = (i ~/ 2) + 1 < currentIndex;
          return Expanded(
            child: Container(height: 2, color: done ? _accent : const Color(0xFFCBD5E1)),
          );
        }
        final step = i ~/ 2;
        final done = step < currentIndex;
        final active = step == currentIndex - 1;
        return Column(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done || active ? _accent : const Color(0xFFCBD5E1),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  if (active)
                    BoxShadow(color: _accent.withValues(alpha: 0.5), blurRadius: 6, spreadRadius: 1),
                ],
              ),
              child: done
                  ? const Icon(Icons.check_rounded, size: 10, color: Colors.white)
                  : null,
            ),
            const SizedBox(height: 3),
            Text(
              labels[step],
              style: GoogleFonts.inter(
                fontSize: 9.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: done || active ? _accent : const Color(0xFF94A3B8),
              ),
            ),
          ],
        );
      }),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'delivered':
      case 'completed':
        return const Color(0xFF047857);
      case 'cancelled':
      case 'rejected':
        return const Color(0xFFB91C1C);
      case 'in_transit':
      case 'picked_up':
      case 'on_the_way':
      case 'assigned':
        return const Color(0xFF0288D1);
      default:
        return const Color(0xFFB45309);
    }
  }

  void _openTripDetail(Map<String, dynamic> trip) {
    final id = strOf(trip, ['id', 'bookingId']);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransporterTripDetailPage(bookingId: id, lang: widget.lang),
      ),
    ).then((_) => _load());
  }

  // ==========================================
  // TAB 2 — BILTY GENERATOR
  // ==========================================
  Widget _buildBilty() {
    if (_completedTrips.isEmpty) {
      return farmerEmptyState(
        Icons.receipt_long_outlined,
        trLang(widget.lang, 'No delivered/completed trips available for bilty generation.',
            'बिल्टी के लिए कोई डिलीवर्ड/पूर्ण ट्रिप उपलब्ध नहीं।',
            'बिल्टीसाठी कोणतीही डिलिव्हर/पूर्ण ट्रिप उपलब्ध नाही.'),
        trLang(
          widget.lang,
          'Generate Bilty (Consignment Note) — confirmed deliveries appear here.',
          'बिल्टी (कंसाइनमेंट नोट) बनाएँ — पक्की डिलीवरी यहाँ दिखेगी।',
          'बिल्टी (कन्साइनमेंट नोट) तयार करा — निश्चित डिलिव्हरी येथे दिसेल.',
        ),
        _accent,
      );
    }
    return Column(
      children: [
        for (final trip in _completedTrips)
          farmerCard(
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE1F5FE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.receipt_long_rounded, color: _accent, size: 20),
                ),
                title: Text(
                  '${strOf(trip, ['pickup', 'pickupLocation', 'from'])} ➔ ${strOf(trip, ['drop', 'dropLocation', 'to'])}',
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  trLang(widget.lang, 'Generate Bilty (Consignment Note)', 'बिल्टी बनाएँ (कंसाइनमेंट नोट)',
                      'बिल्टी तयार करा (कन्साइनमेंट नोट)'),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TransporterTripDetailPage(
                      bookingId: strOf(trip, ['id', 'bookingId']),
                      lang: widget.lang,
                      initialTab: 1,
                    ),
                  ),
                ).then((_) => _load()),
              ),
            ),
          ),
      ],
    );
  }

  // ==========================================
  // TAB 3 — TRIP P&L
  // ==========================================
  Widget _buildTripPnl() {
    final gross = _completedTrips.fold<num>(0, (sum, b) => sum + _bookingFare(b));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        farmerCard(
          borderColor: _accent.withValues(alpha: 0.25),
          child: Column(
            children: [
              Row(
                children: [
                  _plStat(trLang(widget.lang, 'Trips Completed', 'पूर्ण ट्रिप्स', 'पूर्ण झालेल्या ट्रिप्स'),
                      '${_completedTrips.length}', const Color(0xFF1E293B)),
                  _plStat(trLang(widget.lang, 'Gross Revenue', 'सकल आय', 'एकूण उत्पन्न'),
                      '₹${gross.round()}', const Color(0xFF047857)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _plStat(trLang(widget.lang, 'Platform Commission', 'प्लेटफ़ॉर्म कमीशन', 'प्लॅटफॉर्म कमिशन'),
                      '₹0', const Color(0xFF1E293B)),
                  _plStat(trLang(widget.lang, 'Est. Net Profit', 'अनुमानित शुद्ध लाभ', 'अंदाजे निव्वळ नफा'),
                      '₹${gross.round()}', const Color(0xFF0288D1)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          trLang(widget.lang, 'Completed Trips — Fare Record', 'पूर्ण ट्रिप्स — किराया रिकॉर्ड',
              'पूर्ण ट्रिप्स — भाडे रेकॉर्ड'),
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
        ),
        const SizedBox(height: 8),
        if (_completedTrips.isEmpty)
          farmerEmptyState(
            Icons.calculate_outlined,
            trLang(widget.lang, 'No completed trips yet', 'अभी कोई पूर्ण ट्रिप नहीं',
                'अजून कोणतीही पूर्ण ट्रिप नाही'),
            trLang(widget.lang, 'Completed trips appear here with their fare record.',
                'पूर्ण ट्रिप्स यहाँ अपने किराया रिकॉर्ड के साथ दिखेंगी।',
                'पूर्ण ट्रिप्स त्यांच्या भाडे रेकॉर्डसह येथे दिसतील.'),
            _accent,
          )
        else
          for (final trip in _completedTrips)
            farmerCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${strOf(trip, ['pickup', 'pickupLocation', 'from'])} ➔ ${strOf(trip, ['drop', 'dropLocation', 'to'])}',
                            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            trLang(widget.lang, 'Fare collected directly from the farmer · platform fee ₹0',
                                'किराया सीधे किसान से प्राप्त · प्लेटफ़ॉर्म शुल्क ₹0',
                                'भाडे थेट शेतकऱ्याकडून मिळाले · प्लॅटफॉर्म शुल्क ₹0'),
                            style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '₹${_bookingFare(trip).round()}',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF047857)),
                    ),
                  ],
                ),
              ),
            ),
      ],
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
}

/// Fare Estimate card (web TransporterHome): vehicle type from the rate card
/// catalog + distance (km) → POST /v1/transport/fare-estimate → Total.
class _FareEstimateCard extends StatefulWidget {
  final Color accent;
  final String lang;
  final List<Map<String, dynamic>> catalog;
  final String? busyId;

  const _FareEstimateCard({required this.accent, required this.lang, required this.catalog, this.busyId});

  @override
  State<_FareEstimateCard> createState() => _FareEstimateCardState();
}

class _FareEstimateCardState extends State<_FareEstimateCard> {
  // Empty by default (2026-12-15) — the web shows 100 as a placeholder hint.
  final _distanceCtrl = TextEditingController();
  String? _vehicleType;
  bool _busy = false;
  Map<String, dynamic>? _result;
  String? _error;

  String _t(String en, String hi, String mr) =>
      widget.lang == 'hi' ? hi : widget.lang == 'mr' ? mr : en;

  @override
  void dispose() {
    _distanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _estimate() async {
    final km = num.tryParse(_distanceCtrl.text.trim());
    if (_vehicleType == null || _vehicleType!.isEmpty || km == null || km <= 0) {
      setState(() => _error = _t('Select a vehicle type and enter the distance.',
          'वाहन प्रकार चुनें और दूरी दर्ज करें।', 'वाहन प्रकार निवडा आणि अंतर टाका.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ApiService.estimateTransportFare(_vehicleType!, km);
      if (mounted) setState(() => _result = result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final types = widget.catalog
        .map((v) => strOf(v, ['type', 'vehicleType']).trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();

    return farmerCard(
      borderColor: accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calculate_outlined, size: 15, color: accent),
              const SizedBox(width: 6),
              Text(
                _t('Fare Estimate', 'किराया अनुमान', 'भाडे अंदाज'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (types.isEmpty)
            Text(
              _t('No vehicle types on the rate card', 'दर कार्ड पर कोई वाहन प्रकार नहीं',
                  'दर कार्डवर कोणतेही वाहन प्रकार नाही'),
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
            )
          else ...[
            DropdownButtonFormField<String>(
              initialValue: _vehicleType,
              decoration: farmerInputDeco(_t('Vehicle type', 'वाहन प्रकार', 'वाहन प्रकार')),
              items: [
                for (final t in types)
                  DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))),
              ],
              onChanged: (v) => setState(() => _vehicleType = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _distanceCtrl,
              keyboardType: TextInputType.number,
              decoration: farmerInputDeco(
                _t('Distance (km)', 'दूरी (किमी)', 'अंतर (किमी)'),
                icon: Icons.route_rounded,
                hint: _t('e.g. 100', 'जैसे 100', 'उदा. 100'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: _busy ? null : _estimate,
                icon: _busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.currency_rupee_rounded, size: 16),
                label: Text(
                  _t('Estimate Fare', 'किराया अनुमान लगाएँ', 'भाडे अंदाज करा'),
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: GoogleFonts.inter(fontSize: 11, color: Colors.red.shade700)),
          ],
          if (_result != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFE1F5FE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_t('Total', 'कुल', 'एकूण')}: ₹${(numOf(_result!, ['totalFare']) ?? 0).round()}',
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF01579B)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '${_t('Base', 'बेस', 'बेस')}: ₹${(numOf(_result!, ['baseFare']) ?? 0).round()}',
                      '${_t('Distance', 'दूरी', 'अंतर')}: ₹${(numOf(_result!, ['distanceFare']) ?? 0).round()}',
                      '${_t('Labour', 'मज़दूरी', 'मजुरी')}: ₹${(numOf(_result!, ['loadingLabor']) ?? 0).round()}',
                      '${_t('Toll', 'टोल', 'टोल')}: ₹${(numOf(_result!, ['tollEstimate']) ?? 0).round()}',
                    ].join(' · '),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF01579B)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
