// ==========================================================================
// TRANSPORTER PAGE (docs/06) — Dashboard cockpit
// Web parity: /transporter (Logistics Desk) — 4 tabs: Load Board (available
// loads + bidding), Live Trips (active trip management), Bilty (digital
// consignment notes), Trip P&L (per-trip profit & loss) + trip detail view
// (/transporter/trips/:id → TransporterTripDetailPage).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';
import 'transporter_trip_detail_page.dart';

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
  List<Map<String, dynamic>> _trips = [];
  List<Map<String, dynamic>> _vehicles = [];
  Map<String, dynamic> _ledger = {};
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
      // Live trips = bookings that are accepted or in transit.
      ApiService.getTransportBookings(),
      ApiService.getMyTransportVehicles(),
      ApiService.getTransportLedger(),
    ]);
    if (!mounted) return;
    setState(() {
      _loads = results[0] as List<Map<String, dynamic>>;
      _myBids = results[1] as List<Map<String, dynamic>>;
      final bookings = results[2] as List<Map<String, dynamic>>;
      _trips = bookings.where((b) {
        final s = strOf(b, ['status']).toLowerCase();
        return s == 'accepted' || s == 'in_transit' || s == 'assigned' ||
            s == 'picked_up' || s == 'on_the_way';
      }).toList();
      _vehicles = results[3] as List<Map<String, dynamic>>;
      _ledger = results[4] as Map<String, dynamic>;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _biltyTrips => _trips.where((b) {
        final s = strOf(b, ['status']).toLowerCase();
        return s != 'cancelled';
      }).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Load Board', 'लोड बोर्ड', 'लोड बोर्ड'),
              trLang(widget.lang, 'Live Trips', 'लाइव ट्रिप्स', 'लाइव ट्रिप्स'),
              trLang(widget.lang, 'Bilty', 'बिल्टी', 'बिल्टी'),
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
                        0 => _buildLoadBoard(),
                        1 => _buildLiveTrips(),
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
                      trLang(widget.lang, 'Load Board · Live Trips · Bilty · Trip P&L',
                          'लोड बोर्ड · लाइव ट्रिप्स · बिल्टी · ट्रिप P&L',
                          'लोड बोर्ड · लाइव ट्रिप्स · बिल्टी · ट्रिप P&L'),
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
  // TAB 0 — LOAD BOARD
  // ==========================================
  Widget _buildLoadBoard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_myBids.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Icon(Icons.gavel_rounded, size: 15, color: _accent),
                const SizedBox(width: 6),
                Text(
                  trLang(widget.lang, 'My bids: ${_myBids.length}',
                      'मेरी बोलियाँ: ${_myBids.length}', 'माझ्या बोली: ${_myBids.length}'),
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: _accent),
                ),
              ],
            ),
          ),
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
      ],
    );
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
                trLang(widget.lang, 'Bid fare', 'किराया बोली', 'भाडे बोली'),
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
                  trLang(widget.lang, 'Your fare (₹)', 'आपका किराया (₹)', 'तुमचे भाडे (₹)'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              if (vehicleNames.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: vehicleId,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Vehicle (optional)', 'वाहन (वैकल्पिक)', 'वाहन (ऐच्छिक)'),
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
                  trLang(widget.lang, 'Notes (optional)', 'टिप्पणी (वैकल्पिक)', 'टीप (ऐच्छिक)'),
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
                            trLang(widget.lang, 'Bid placed on load $id.', 'लोड $id पर बोली लगी।',
                                'लोड $id वर बोली लागली.'),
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
  // TAB 1 — LIVE TRIPS
  // ==========================================
  Widget _buildLiveTrips() {
    if (_trips.isEmpty) {
      return farmerEmptyState(
        Icons.alt_route_rounded,
        trLang(widget.lang, 'No live trips', 'कोई लाइव ट्रिप नहीं', 'कोणतीही लाइव ट्रिप नाही'),
        trLang(
          widget.lang,
          'Accepted bookings appear here with trip management actions.',
          'स्वीकृत बुकिंग यहाँ ट्रिप प्रबंधन क्रियाओं के साथ दिखेगी।',
          'स्वीकृत बुकिंग येथे ट्रिप व्यवस्थापन कृतींसह दिसेल.',
        ),
        _accent,
      );
    }
    return Column(
      children: [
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
                trLang(widget.lang, 'Open trip detail →', 'ट्रिप विवरण खोलें →', 'ट्रिप तपशील उघडा →'),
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
        return const Color(0xFF047857);
      case 'cancelled':
      case 'rejected':
        return const Color(0xFFB91C1C);
      case 'in_transit':
      case 'picked_up':
      case 'on_the_way':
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
  // TAB 2 — BILTY
  // ==========================================
  Widget _buildBilty() {
    if (_biltyTrips.isEmpty) {
      return farmerEmptyState(
        Icons.receipt_long_outlined,
        trLang(widget.lang, 'No consignment notes yet', 'अभी कोई बिल्टी नहीं',
            'अजून कोणती बिल्टी नाही'),
        trLang(
          widget.lang,
          'Digital bilty (consignment notes) are generated for confirmed trips.',
          'पक्की ट्रिपों के लिए डिजिटल बिल्टी बनती है।',
          'निश्चित ट्रिपसाठी डिजिटल बिल्टी तयार होते.',
        ),
        _accent,
      );
    }
    return Column(
      children: [
        for (final trip in _biltyTrips)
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
                  trLang(widget.lang, 'Tap to view digital bilty', 'डिजिटल बिल्टी देखने के लिए टैप करें',
                      'डिजिटल बिल्टी पाहण्यासाठी टॅप करा'),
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
    final dues = (numOf(_ledger, ['platformDuesPaisa']) ?? 0) / 100;
    final compensation = (numOf(_ledger, ['compensationEarnedPaisa']) ?? 0) / 100;
    final penalties = (numOf(_ledger, ['penaltiesChargedPaisa']) ?? 0) / 100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        farmerCard(
          borderColor: _accent.withValues(alpha: 0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trLang(widget.lang, 'Wallet & platform ledger', 'वॉलेट व प्लेटफ़ॉर्म लेजर',
                    'वॉलेट व प्लॅटफॉर्म लेजर'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _plItem(trLang(widget.lang, 'Dues', 'बकाया', 'थकबाकी'), '₹${dues.round()}', const Color(0xFFB45309)),
                  _plItem(trLang(widget.lang, 'Compensation', 'मुआवज़ा', 'भरपाई'), '₹${compensation.round()}', const Color(0xFF047857)),
                  _plItem(trLang(widget.lang, 'Penalties', 'जुर्माना', 'दंड'), '₹${penalties.round()}', const Color(0xFFB91C1C)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          trLang(widget.lang, 'Per-trip P&L — open a trip to see fare vs expenses:',
              'प्रति-ट्रिप लाभ-हानि — किराया बनाम खर्च देखने ट्रिप खोलें:',
              'प्रति-ट्रिप नफा-तोटा — भाडे विरुद्ध खर्च पाहण्यासाठी ट्रिप उघडा:'),
          style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
        ),
        const SizedBox(height: 8),
        if (_biltyTrips.isEmpty)
          farmerEmptyState(
            Icons.calculate_outlined,
            trLang(widget.lang, 'No trips to analyse', 'विश्लेषण के लिए कोई ट्रिप नहीं',
                'विश्लेषणासाठी कोणतीही ट्रिप नाही'),
            trLang(widget.lang, 'Trip profit & loss appears once a trip is accepted.',
                'ट्रिप स्वीकार होते ही लाभ-हानि दिखेगी।', 'ट्रिप स्वीकार झाल्यावर नफा-तोटा दिसेल.'),
            _accent,
          )
        else
          ..._biltyTrips.map((trip) => farmerCard(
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
                      child: const Icon(Icons.calculate_rounded, color: _accent, size: 20),
                    ),
                    title: Text(
                      '${strOf(trip, ['pickup', 'pickupLocation', 'from'])} ➔ ${strOf(trip, ['drop', 'dropLocation', 'to'])}',
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${trLang(widget.lang, 'Fare', 'किराया', 'भाडे')}: ₹${(numOf(trip, ['fareRupees', 'agreedFare', 'fare', 'quotedFare']) ?? 0).round()} · ${strOf(trip, ['status'], '')}',
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TransporterTripDetailPage(
                          bookingId: strOf(trip, ['id', 'bookingId']),
                          lang: widget.lang,
                          initialTab: 2,
                        ),
                      ),
                    ).then((_) => _load()),
                  ),
                ),
              )),
      ],
    );
  }

  Widget _plItem(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
          const SizedBox(height: 3),
          Text(value,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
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
}
