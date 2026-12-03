// ==========================================================================
// FARMER PAGE (docs/02) — dedicated page (converted from modal sheet)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import 'farmer_page_common.dart';
import 'transport_booking_detail_page.dart';

final List<Map<String, dynamic>> _localTransportBookings = [];

class BookVehiclePage extends StatefulWidget {
  final String lang;
  const BookVehiclePage({super.key, this.lang = 'en'});

  @override
  State<BookVehiclePage> createState() => _BookVehiclePageState();
}

class _BookVehiclePageState extends State<BookVehiclePage> {
  static const Color _accent = Color(0xFFBE123C);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _bookings = [];

  // Booking form state
  final _pickupCtrl = TextEditingController();
  final _dropCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController();
  final _commodityCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  String _vehicleType = 'mini_truck';
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  Map<String, dynamic>? _fare;
  bool _estimating = false;
  bool _booking = false;
  bool _fareIsLocal = false;

  static const Map<String, Map<String, dynamic>> _vehicleTypes = {
    'mini_truck': {'label': 'Mini Truck (1.5T)', 'base': 300.0, 'perKm': 22.0},
    'pickup_8ft': {'label': 'Pickup Van (8 ft)', 'base': 250.0, 'perKm': 18.0},
    'tractor_trolley': {'label': 'Tractor Trolley', 'base': 200.0, 'perKm': 15.0},
    'eicher_14ft': {'label': 'Eicher 14 ft (5T)', 'base': 600.0, 'perKm': 32.0},
    'truck_10wheel': {'label': '10-Wheeler Truck (12T)', 'base': 900.0, 'perKm': 42.0},
  };

  @override
  void initState() {
    super.initState();
    _load();
    StorageService.getUser().then((u) {
      if (u != null && mounted && _pickupCtrl.text.isEmpty) {
        _pickupCtrl.text = [u.village, u.district].where((e) => (e ?? '').isNotEmpty).join(', ');
      }
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final server = await ApiService.getTransportBookings();
    if (!mounted) return;
    setState(() {
      _bookings = [..._localTransportBookings, ...server];
      _loading = false;
    });
  }

  Future<void> _estimateFare() async {
    final km = double.tryParse(_distanceCtrl.text) ?? 0;
    if (km <= 0) {
      farmerToast(context, trLang(widget.lang, 'Enter trip distance in km', 'दूरी (किमी) दर्ज करें', 'अंतर (किमी) भरा'), Colors.red.shade700);
      return;
    }
    setState(() {
      _estimating = true;
      _fare = null;
    });
    try {
      final res = await ApiService.getTransportFareEstimate(vehicleType: _vehicleType, distanceKm: km);
      setState(() {
        _fare = res;
        _fareIsLocal = false;
      });
    } on ApiException {
      // Server fare table has no rate for this type yet — indicative local estimate.
      final cfg = _vehicleTypes[_vehicleType]!;
      final base = cfg['base'] as double;
      final perKm = cfg['perKm'] as double;
      setState(() {
        _fare = {
          'baseFare': base,
          'distanceFare': perKm * km,
          'totalFare': base + perKm * km,
        };
        _fareIsLocal = true;
      });
    } finally {
      if (mounted) setState(() => _estimating = false);
    }
  }

  Future<void> _confirmBooking() async {
    final pickup = _pickupCtrl.text.trim();
    final drop = _dropCtrl.text.trim();
    final km = double.tryParse(_distanceCtrl.text) ?? 0;
    if (pickup.isEmpty || drop.isEmpty || km <= 0) {
      farmerToast(
        context,
        trLang(widget.lang, 'Fill pickup, drop and distance first', 'पिकअप, ड्रॉप और दूरी भरें', 'पिकअप, ड्रॉप व अंतर भरा'),
        Colors.red.shade700,
      );
      return;
    }
    setState(() => _booking = true);
    final dateStr = _date.toIso8601String().substring(0, 10);
    final map = <String, dynamic>{
      'id': 'tb_${DateTime.now().millisecondsSinceEpoch}',
      'vehicleType': _vehicleTypes[_vehicleType]!['label'],
      'pickup': pickup,
      'drop': drop,
      'distanceKm': km,
      'date': dateStr,
      'commodity': _commodityCtrl.text.trim(),
      'weightQuintals': _weightCtrl.text.trim(),
      'fare': _fare?['totalFare'],
      'status': 'Booked',
    };
    try {
      final res = await ApiService.createTransportBooking(
        vehicleType: _vehicleType,
        distanceKm: km,
        pickup: pickup,
        drop: drop,
        date: dateStr,
        commodity: _commodityCtrl.text.trim(),
        weightQuintals: double.tryParse(_weightCtrl.text),
      );
      map['id'] = strOf(res, ['id', '_id'], map['id'] as String);
      map['status'] = strOf(res, ['status'], 'Booked');
    } on ApiException {
      // Offline / fare-table gap — keep a local booking so the farmer's flow continues.
      map['status'] = 'Pending Confirmation';
    }
    _localTransportBookings.insert(0, map);
    await _load();
    if (mounted) {
      setState(() {
        _booking = false;
        _tab = 1;
      });
      farmerToast(
        context,
        trLang(widget.lang, 'Vehicle booked! Transporters are being notified.', 'वाहन बुक हुआ! ट्रांसपोर्टर को सूचना भेजी गई।', 'वाहन बुक झाला! ट्रान्सपोर्टरला सूचना पाठवली.'),
        _accent,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Book Vehicle (वाहन बुकिंग)', 'ट्रांसपोर्ट वाहन बुक करें', 'वाहन बुक करा'),
      subtitle: trLang(
        widget.lang,
        'Farm-to-mandi transport with live fare estimate & POD tracking',
        'फार्म से मंडी परिवहन — लाइव किराया अनुमान व डिलीवरी ट्रैकिंग',
        'शेत ते मंडी वाहतूक — लाइव्ह भाडे अंदाज व डिलिव्हरी ट्रॅकिंग',
      ),
      icon: Icons.local_shipping_rounded,
      iconColor: _accent,
      scrollable: false,
      child: Column(
        children: [
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Book Vehicle', 'वाहन बुक करें', 'वाहन बुक करा'),
              trLang(widget.lang, 'My Bookings', 'मेरी बुकिंग', 'माझ्या बुकिंग'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _tab == 0 ? _buildBookingForm() : _buildBookings(),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingForm() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        DropdownButtonFormField<String>(
          initialValue: _vehicleType,
          decoration: farmerInputDeco(trLang(widget.lang, 'Vehicle Type', 'वाहन प्रकार', 'वाहन प्रकार'), icon: Icons.local_shipping_outlined),
          items: _vehicleTypes.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value['label'] as String)))
              .toList(),
          onChanged: (v) => setState(() {
            _vehicleType = v ?? 'mini_truck';
            _fare = null;
          }),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _pickupCtrl,
          decoration: farmerInputDeco(trLang(widget.lang, 'Pickup (Farm/Village)', 'पिकअप (खेत/गांव)', 'पिकअप (शेत/गाव)'), icon: Icons.my_location_rounded),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _dropCtrl,
          decoration: farmerInputDeco(trLang(widget.lang, 'Drop (Mandi/Market)', 'ड्रॉप (मंडी/बाज़ार)', 'ड्रॉप (मंडी/बाजार)'), icon: Icons.location_on_rounded),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _distanceCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() => _fare = null),
                decoration: farmerInputDeco(trLang(widget.lang, 'Distance (km)', 'दूरी (किमी)', 'अंतर (किमी)'), icon: Icons.route_rounded),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 60)),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                child: InputDecorator(
                  decoration: farmerInputDeco(trLang(widget.lang, 'Date', 'तारीख', 'तारखा'), icon: Icons.calendar_month_rounded),
                  child: Text(
                    _date.toIso8601String().substring(0, 10),
                    style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF334155)),
                  ),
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
                controller: _commodityCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Commodity (optional)', 'माल (वैकल्पिक)', 'माल (ऐच्छिक)')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _weightCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Weight (Qtl)', 'वज़न (क्विंटल)', 'वजन (क्विंटल)')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _estimating ? null : _estimateFare,
          icon: _estimating
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: _accent))
              : const Icon(Icons.calculate_rounded, size: 16),
          label: Text(trLang(widget.lang, 'Get Fare Estimate', 'किराया अनुमान पाएं', 'भाडे अंदाज मिळवा')),
          style: OutlinedButton.styleFrom(
            foregroundColor: _accent,
            side: const BorderSide(color: _accent),
            padding: const EdgeInsets.symmetric(vertical: 12),
            textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
        if (_fare != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFECDD3)),
            ),
            child: Column(
              children: [
                _fareRow(trLang(widget.lang, 'Base Fare', 'आधार किराया', 'मूल भाडे'), _fare!['baseFare']),
                _fareRow(trLang(widget.lang, 'Distance Fare', 'दूरी किराया', 'अंतर भाडे'), _fare!['distanceFare']),
                if ((_fare!['tollEstimate'] as num?) != null && (_fare!['tollEstimate'] as num) > 0)
                  _fareRow(trLang(widget.lang, 'Toll Estimate', 'टोल अनुमान', 'टोल अंदाज'), _fare!['tollEstimate']),
                const Divider(height: 14, color: Color(0xFFFECDD3)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      trLang(widget.lang, 'Total Fare', 'कुल किराया', 'एकूण भाडे'),
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF9F1239)),
                    ),
                    Text(
                      '₹${_numText(_fare!['totalFare'])}',
                      style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF9F1239)),
                    ),
                  ],
                ),
                if (_fareIsLocal)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      trLang(
                        widget.lang,
                        'Indicative estimate — final fare confirmed by transporter.',
                        'अनुमानित किराया — अंतिम किराया ट्रांसपोर्टर तय करेगा।',
                        'अंदाजे भाडे — अंतिम भाडे ट्रान्सपोर्टर ठरवेल.',
                      ),
                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF9F1239)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _booking ? null : _confirmBooking,
            icon: _booking
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_circle_rounded, size: 17),
            label: Text(trLang(widget.lang, 'Confirm Booking', 'बुकिंग पक्की करें', 'बुकिंग निश्चित करा')),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              textStyle: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ],
    );
  }

  String _numText(dynamic v) {
    if (v is num) return v.round().toString();
    return '$v';
  }

  Widget _fareRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B))),
          Text('₹${_numText(value)}', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
        ],
      ),
    );
  }

  // Web parity: /farmer/transport status chips (All / Ongoing / Upcoming / Previous / Cancelled)
  String _statusFilter = 'all';

  List<Map<String, dynamic>> get _filteredBookings {
    switch (_statusFilter) {
      case 'ongoing':
        return _bookings.where((b) {
          final s = strOf(b, ['status'], '').toLowerCase();
          return s.contains('transit') || s.contains('assign') || s.contains('accept') || s.contains('progress');
        }).toList();
      case 'upcoming':
        return _bookings.where((b) {
          final s = strOf(b, ['status'], '').toLowerCase();
          return s.contains('book') || s.contains('pending') || s.contains('confirm') || s.contains('request');
        }).toList();
      case 'previous':
        return _bookings.where((b) => strOf(b, ['status'], '').toLowerCase().contains('deliver')).toList();
      case 'cancelled':
        return _bookings.where((b) => strOf(b, ['status'], '').toLowerCase().contains('cancel')).toList();
      default:
        return _bookings;
    }
  }

  Widget _buildBookings() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: _accent));
    final filters = [
      ('all', trLang(widget.lang, 'All', 'सभी', 'सर्व')),
      ('ongoing', trLang(widget.lang, 'Ongoing', 'चालू', 'सुरू')),
      ('upcoming', trLang(widget.lang, 'Upcoming', 'आगामी', 'आगामी')),
      ('previous', trLang(widget.lang, 'Previous', 'पिछली', 'मागील')),
      ('cancelled', trLang(widget.lang, 'Cancelled', 'रद्द', 'रद्द')),
    ];
    final visible = _filteredBookings;
    return Column(
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            itemCount: filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final (id, label) = filters[i];
              final active = _statusFilter == id;
              return GestureDetector(
                onTap: () => setState(() => _statusFilter = id),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: active ? _accent : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: active ? _accent : const Color(0xFFCBD5E1)),
                  ),
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: active ? Colors.white : const Color(0xFF64748B),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? farmerEmptyState(
                  Icons.local_shipping_outlined,
                  trLang(widget.lang, 'No bookings in this view', 'इस दृश्य में कोई बुकिंग नहीं', 'या यादीत बुकिंग नाही'),
                  trLang(
                    widget.lang,
                    'Book a vehicle from the first tab — tracking appears here.',
                    'पहले टैब से वाहन बुक करें — ट्रैकिंग यहां दिखेगी।',
                    'पहिल्या टॅबमधून वाहन बुक करा — ट्रॅकिंग येथे दिसेल.',
                  ),
                  _accent,
                )
              : RefreshIndicator(
                  color: _accent,
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: visible.map((b) {
          final id = strOf(b, ['id', '_id']);
          final status = strOf(b, ['status'], 'Booked');
          final delivered = status.toLowerCase().contains('deliver');
          final cancelled = status.toLowerCase().contains('cancel');
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TransportBookingDetailPage(lang: widget.lang, booking: b),
                ),
              ).then((_) => _load());
            },
            child: farmerCard(
            borderColor: const Color(0xFFFECDD3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1F2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.local_shipping_rounded, color: _accent, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strOf(b, ['vehicleType', 'vehicle'], trLang(widget.lang, 'Vehicle', 'वाहन', 'वाहन')),
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                          ),
                          Text(
                            '${strOf(b, ['date'], '')} • ${b['distanceKm'] ?? '—'} km',
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    farmerStatusChip(
                      status.toUpperCase(),
                      cancelled
                          ? const Color(0xFFB91C1C)
                          : delivered
                              ? const Color(0xFF15803D)
                              : const Color(0xFFB45309),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.my_location_rounded, size: 12, color: Color(0xFF15803D)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        strOf(b, ['pickup'], '—'),
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF334155)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.location_on_rounded, size: 12, color: _accent),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        strOf(b, ['drop'], '—'),
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF334155)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (b['fare'] != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${trLang(widget.lang, 'Fare', 'किराया', 'भाडे')}: ₹${_numText(b['fare'])}',
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF9F1239)),
                  ),
                ],
                if (!delivered && !cancelled && id.isNotEmpty) ...[
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showPodDialog(b),
                          icon: const Icon(Icons.qr_code_rounded, size: 15),
                          label: Text(trLang(widget.lang, 'POD OTP', 'POD OTP', 'POD OTP')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _accent,
                            side: const BorderSide(color: _accent),
                            textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final ok = await ApiService.confirmTransportDelivery(id);
                            if (mounted) {
                              farmerToast(
                                context,
                                ok
                                    ? trLang(widget.lang, 'Delivery confirmed!', 'डिलीवरी पक्की हुई!', 'डिलिव्हरी निश्चित झाली!')
                                    : trLang(widget.lang, 'Could not confirm yet', 'अभी पक्का नहीं हो सका', 'आत्ता निश्चित करू शकलो नाही'),
                                ok ? const Color(0xFF15803D) : Colors.red.shade700,
                              );
                              if (ok) {
                                setState(() => b['status'] = 'Delivered');
                                _localTransportBookings.removeWhere((e) => e['id'] == id);
                              }
                            }
                          },
                          icon: const Icon(Icons.done_all_rounded, size: 15),
                          label: Text(trLang(widget.lang, 'Delivered', 'डिलीवर हुआ', 'डिलिव्हर झाला')),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D),
                            foregroundColor: Colors.white,
                            textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          );
        }).toList(),
                  ),
                ),
              ),
              ],
            );
  }

  void _showPodDialog(Map<String, dynamic> booking) {
    final id = strOf(booking, ['id', '_id']);
    showDialog(
      context: context,
      builder: (ctx) => FutureBuilder<Map<String, dynamic>>(
        future: id.startsWith('tb_') ? Future.value(<String, dynamic>{}) : ApiService.getTransportPodOtp(id),
        builder: (ctx, snap) {
          final otp = snap.data == null ? '' : strOf(snap.data!, ['otp', 'podOtp', 'code']);
          return AlertDialog(
            title: Text(
              trLang(widget.lang, 'Proof of Delivery OTP', 'डिलीवरी प्रमाण OTP', 'डिलिव्हरी पुरावा OTP'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  trLang(
                    widget.lang,
                    'Share this OTP with the driver only after receiving your produce.',
                    'यह OTP ड्राइवर को तभी दें जब माल मिल जाए।',
                    'हा OTP ड्रायव्हरला माल मिळाल्यावरच द्या.',
                  ),
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFECDD3)),
                  ),
                  child: Text(
                    snap.connectionState == ConnectionState.waiting
                        ? '••••'
                        : (otp.isNotEmpty ? otp : '----'),
                    style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 6, color: const Color(0xFF9F1239)),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(trLang(widget.lang, 'Close', 'बंद करें', 'बंद करा'))),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================================
