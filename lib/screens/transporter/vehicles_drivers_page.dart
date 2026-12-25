// ==========================================================================
// TRANSPORTER PAGE (docs/06) — Vehicles and Drivers
// Web parity: /transporter/fleet — vehicle cards (number-plate chip,
// capacity, availability, driver row) + fleet drivers. API: /v1/transport/
// vehicles/my|POST|PUT|DELETE, .../availability (availableDates),
// .../calendar, /v1/transport/drivers.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/api_service.dart';
import '../../utils/transporter_local.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';

class TransporterVehiclesPage extends StatefulWidget {
  final String lang;
  const TransporterVehiclesPage({super.key, this.lang = 'en'});

  @override
  State<TransporterVehiclesPage> createState() => _TransporterVehiclesPageState();
}

class _TransporterVehiclesPageState extends State<TransporterVehiclesPage> {
  static const Color _accent = Color(0xFF0288D1);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _vehicles = [];
  List<Map<String, dynamic>> _drivers = [];
  Map<String, Map<String, dynamic>> _licences = {};
  String? _busyId;
  String? _loadError;

  static const _vehicleTypes = [
    'Tata Ace', 'Pickup / Bolero', 'Mini Truck 3.5T', 'Truck 10T',
    'Truck 16T', 'Tractor + Trolley', 'Tractor Trailer', 'Container 19T',
  ];

  /// Dropdown sentinel for the free-text "type your own" option (the server
  /// accepts any vehicleType string — live-verified with a custom type).
  static const _otherType = '__other__';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final results = await Future.wait([
      ApiService.getMyTransportVehicles(),
      ApiService.getTransportDrivers(),
      DriverLicenceStore.load(),
    ]);
    if (!mounted) return;
    setState(() {
      _vehicles = results[0] as List<Map<String, dynamic>>;
      _drivers = results[1] as List<Map<String, dynamic>>;
      _licences = results[2] as Map<String, Map<String, dynamic>>;
      _loadError = ApiService.lastLoadError(ApiService.tagTransporterVehicles);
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
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Vehicles (${_vehicles.length})', 'वाहन (${_vehicles.length})',
                  'वाहने (${_vehicles.length})'),
              trLang(widget.lang, 'Drivers (${_drivers.length})', 'ड्राइवर (${_drivers.length})',
                  'चालक (${_drivers.length})'),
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
                    : _tab == 0 ? _buildVehicles() : _buildDrivers(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(
          _tab == 0
              ? trLang(widget.lang, 'Add vehicle', 'वाहन जोड़ें', 'वाहन जोडा')
              : trLang(widget.lang, 'Add driver', 'ड्राइवर जोड़ें', 'चालक जोडा'),
          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        onPressed: () => _tab == 0 ? _showVehicleForm() : _showDriverForm(),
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
                child: const Icon(Icons.local_shipping_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Vehicles and Drivers', 'वाहन और ड्राइवर', 'वाहने व चालक'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Fleet management — trucks, availability & crew',
                          'फ़्लीट प्रबंधन — ट्रक, उपलब्धता व क्रू', 'फ्लीट व्यवस्थापन — ट्रक, उपलब्धता व क्रू'),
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
                    FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
                    const SizedBox(width: 8),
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

  // ==========================================
  // VEHICLES
  // ==========================================
  Widget _buildVehicles() {
    if (_loadError != null && _vehicles.isEmpty) {
      return LoadErrorState(
        message: _loadError!,
        onRetry: _load,
        retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
      );
    }
    if (_vehicles.isEmpty) {
      return farmerEmptyState(
        Icons.local_shipping_outlined,
        trLang(widget.lang, 'No vehicles yet', 'अभी कोई वाहन नहीं', 'अजून कोणतेही वाहन नाही'),
        trLang(
          widget.lang,
          'Add your first truck with RC number and capacity — it becomes visible for load bids.',
          'RC नंबर व क्षमता के साथ पहला ट्रक जोड़ें — यह लोड बोली के लिए दिखेगा।',
          'RC क्रमांक व क्षमतेसह पहिले ट्रक जोडा — तो लोड बोलीसाठी दिसेल.',
        ),
        _accent,
      );
    }
    return Column(
      children: [
        for (final v in _vehicles) _buildVehicleCard(v),
      ],
    );
  }

  Widget _buildVehicleCard(Map<String, dynamic> v) {
    final id = strOf(v, ['id', 'vehicleId']);
    final reg = strOf(v, ['registrationNo', 'registrationNumber'], '—');
    final type = strOf(v, ['vehicleType', 'type'], trLang(widget.lang, 'Truck', 'ट्रक', 'ट्रक'));
    final capacity = numOf(v, ['capacityTonnes', 'capacity']);
    final perKm = numOf(v, ['perKmRate']);
    final available = v['availableNow'] == true || v['isAvailable'] == true;
    final driverName = strOf(v, ['driverName']);
    final driverPhone = strOf(v, ['driverPhone']);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F5FE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.local_shipping_rounded, color: _accent, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(type,
                        style: GoogleFonts.inter(
                            fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                    Text(
                      [
                        if (capacity != null)
                          trLang(widget.lang, '${capacity.toStringAsFixed(capacity % 1 == 0 ? 0 : 1)}T capacity',
                              '${capacity.toStringAsFixed(capacity % 1 == 0 ? 0 : 1)}T क्षमता', '${capacity.toStringAsFixed(capacity % 1 == 0 ? 0 : 1)}T क्षमता'),
                        if (perKm != null) '₹${perKm.toStringAsFixed(perKm % 1 == 0 ? 0 : 1)}/km',
                      ].join(' · '),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECEFF1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF90A4AE)),
                    ),
                    child: Text(
                      reg,
                      style: GoogleFonts.inter(
                          fontSize: 11.5, fontWeight: FontWeight.w800, color: const Color(0xFF263238), letterSpacing: 0.5),
                    ),
                  ),
                  const SizedBox(height: 4),
                  farmerStatusChip(
                    available
                        ? trLang(widget.lang, 'Available', 'उपलब्ध', 'उपलब्ध')
                        : trLang(widget.lang, 'Busy', 'व्यस्त', 'व्यस्त'),
                    available ? const Color(0xFF047857) : const Color(0xFF64748B),
                  ),
                ],
              ),
            ],
          ),
          // Driver assignment — the vehicle record itself carries the driver
          // (server has no driver↔vehicle link table): assign = vehicle PUT
          // with the driver's name/phone/licence, unassign = PUT with empty
          // strings (live-verified the server clears them).
          if (driverName.isNotEmpty) ...[
            const Divider(height: 16),
            Row(
              children: [
                const Icon(Icons.badge_outlined, size: 15, color: _accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$driverName${driverPhone.isNotEmpty ? ' · $driverPhone' : ''}',
                    style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red.shade600,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 30),
                  ),
                  onPressed: _busyId == id ? null : () => _unassignDriver(id, reg, driverName),
                  icon: const Icon(Icons.link_off_rounded, size: 14),
                  label: Text(trLang(widget.lang, 'Unassign', 'हटाएं', 'काढा'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ] else ...[
            const Divider(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                ),
                onPressed: _busyId == id ? null : () => _showAssignDriverSheet(v),
                icon: const Icon(Icons.person_add_alt_rounded, size: 15),
                label: Text(trLang(widget.lang, 'Assign driver', 'ड्राइवर नियुक्त करें', 'चालक नेमा'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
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
                  onPressed: _busyId == id ? null : () => _showAvailability(id),
                  icon: const Icon(Icons.event_available_rounded, size: 15),
                  label: Text(trLang(widget.lang, 'Availability', 'उपलब्धता', 'उपलब्धता'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => _showVehicleForm(existing: v),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: Text(trLang(widget.lang, 'Edit', 'संपादित', 'सुधारा'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _busyId == id ? null : () => _confirmDeleteVehicle(id, reg),
                icon: Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red.shade400),
                tooltip: trLang(widget.lang, 'Delete', 'हटाएं', 'काढा'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DRIVERS
  // ==========================================
  Widget _buildDrivers() {
    if (_drivers.isEmpty) {
      return farmerEmptyState(
        Icons.badge_outlined,
        trLang(widget.lang, 'No drivers added', 'कोई ड्राइवर नहीं जोड़ा', 'कोणतेही चालक नाहीत'),
        trLang(
          widget.lang,
          'Add drivers to assign them to trips in one tap.',
          'ट्रिप पर एक टैप में नियुक्त करने के लिए ड्राइवर जोड़ें।',
          'ट्रिपवर एक टॅपमध्ये नेमण्यासाठी चालक जोडा.',
        ),
        _accent,
      );
    }
    return Column(
      children: [
        for (final d in _drivers) _buildDriverCard(d),
      ],
    );
  }

  Widget _buildDriverCard(Map<String, dynamic> d) {
    final id = strOf(d, ['id', 'driverId']);
    final name = strOf(d, ['name'], '—');
    final phone = strOf(d, ['phone']);
    final licence = _licences[id];
    final assigned = _vehicles.where((v) {
      final vn = strOf(v, ['driverName']);
      final vp = strOf(v, ['driverPhone']);
      return (vn.isNotEmpty && vn == name) || (vp.isNotEmpty && vp == phone);
    }).toList();
    return farmerCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        // 2026-12-24: the whole card opens the View-details sheet —
        // name, mobile, driving licence, assigned vehicle.
        onTap: () => _showDriverDetails(d, licence, assigned),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: const Color(0xFFE1F5FE),
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: GoogleFonts.inter(
                          fontSize: 13.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
                  if (phone.isNotEmpty)
                    Text(phone,
                        style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B))),
                  if (assigned.isNotEmpty)
                    Text(
                      '${trLang(widget.lang, 'Assigned to', 'नियुक्त', 'नेमलेले')}: ${assigned.map((v) => strOf(v, ['registrationNo', 'registrationNumber'])).join(', ')}',
                      style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: _accent),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: const Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  /// Pick one of the fleet's drivers and attach it to the vehicle
  /// (vehicle PUT with the driver's name/phone/licence).
  void _showAssignDriverSheet(Map<String, dynamic> vehicle) {
    final vehicleId = strOf(vehicle, ['id', 'vehicleId']);
    final reg = strOf(vehicle, ['registrationNo', 'registrationNumber'], '');
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Text(
                trLang(widget.lang, 'Assign driver to $reg', '$reg को ड्राइवर दें', '$reg ला चालक द्या'),
                style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              ),
            ),
            if (_drivers.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  trLang(widget.lang, 'No drivers in your fleet yet — add one first.',
                      'आपकी फ़्लीट में अभी कोई ड्राइवर नहीं — पहले एक जोड़ें।', 'तुमच्या फ्लीटमध्ये अजून चालक नाही — आधी एक जोडा.'),
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
                ),
              )
            else
              for (final d in _drivers)
                ListTile(
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: const Color(0xFFE1F5FE),
                    child: Text(
                      strOf(d, ['name']).isNotEmpty ? strOf(d, ['name'])[0].toUpperCase() : '?',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: _accent),
                    ),
                  ),
                  title: Text(strOf(d, ['name'], '—'),
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                  subtitle: Text(strOf(d, ['phone']),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _assignDriver(vehicleId, d);
                  },
                ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showDriverForm(vehicleId: vehicleId, vehicleReg: reg);
                  },
                  icon: const Icon(Icons.person_add_alt_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Add new driver', 'नया ड्राइवर जोड़ें', 'नवीन चालक जोडा'),
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _assignDriver(String vehicleId, Map<String, dynamic> d) async {
    final name = strOf(d, ['name']);
    final phone = strOf(d, ['phone']);
    final did = strOf(d, ['id', 'driverId']);
    final licence = _licences[did];
    setState(() => _busyId = vehicleId);
    try {
      await ApiService.assignTransportVehicleDriver(
        vehicleId,
        driverName: name,
        driverPhone: phone,
        driverLicense: strOf(licence ?? const <String, dynamic>{}, ['url']),
      );
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Driver assigned.', 'ड्राइवर नियुक्त हुआ।', 'चालक नेमला.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _unassignDriver(String vehicleId, String reg, String driverName) async {
    setState(() => _busyId = vehicleId);
    try {
      await ApiService.assignTransportVehicleDriver(vehicleId);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, '$driverName unassigned from $reg.', '$driverName को $reg से हटाया गया।', '$driverName ला $reg वरून काढले.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// 2026-12-24 (user request): right after a vehicle is added, offer to
  /// add a driver for it — tapping Add driver opens the driver form which
  /// auto-assigns to this vehicle on save.
  void _promptAddDriverFor(String reg, String vehicleId) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trLang(widget.lang, 'Vehicle added', 'वाहन जुड़ गया', 'वाहन जोडले गेले'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              ),
              const SizedBox(height: 4),
              Text(
                trLang(widget.lang, 'Add a driver for $reg now? You can also do it later from the vehicle card.',
                    'क्या अभी $reg के लिए ड्राइवर जोड़ें? आप बाद में वाहन कार्ड से भी कर सकते हैं।',
                    'आत्ताच $reg साठी चालक जोडायचा? नंतर वाहन कार्डवरूनही करता येते.'),
                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showDriverForm(vehicleId: vehicleId, vehicleReg: reg);
                  },
                  icon: const Icon(Icons.badge_outlined, size: 17),
                  label: Text(trLang(widget.lang, 'Add driver', 'ड्राइवर जोड़ें', 'चालक जोडा'),
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(trLang(widget.lang, 'Skip for now', 'अभी छोड़ें', 'आत्ता वगळा'),
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF64748B))),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// device-local: the server lets a transporter create a driver but not
  /// edit one, so the licence can't be persisted on the driver record) and
  /// the currently assigned vehicle.
  void _showDriverDetails(Map<String, dynamic> d,
      Map<String, dynamic>? licence, List<Map<String, dynamic>> assigned) {
    final name = strOf(d, ['name'], '—');
    final phone = strOf(d, ['phone']);
    final url = strOf(licence ?? const <String, dynamic>{}, ['url']);
    final number = strOf(licence ?? const <String, dynamic>{}, ['number']);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0xFFE1F5FE),
                    child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: _accent)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                        if (phone.isNotEmpty)
                          Text(phone, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B))),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(trLang(widget.lang, 'Driving licence', 'ड्राइविंग लाइसेंस', 'ड्रायव्हिंग परवाना'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
              const SizedBox(height: 6),
              if (url.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(url, height: 150, width: double.infinity, fit: BoxFit.cover,
                      errorBuilder: (context, err, stack) => Text(
                          trLang(widget.lang, 'Licence image unavailable', 'लाइसेंस छवि उपलब्ध नहीं', 'परवाना प्रतिमा उपलब्ध नाही'),
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)))),
                )
              else
                Text(trLang(widget.lang, 'No licence uploaded yet.', 'अभी कोई लाइसेंस अपलोड नहीं हुआ।', 'अजून कोणताही परवाना अपलोड झाला नाही.'),
                    style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8))),
              if (number.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('${trLang(widget.lang, 'Licence no.', 'लाइसेंस नंबर', 'परवाना क्रमांक')}: $number',
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF475569))),
              ],
              const SizedBox(height: 12),
              Text(trLang(widget.lang, 'Assigned vehicle', 'नियुक्त वाहन', 'नेमलेले वाहन'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF334155))),
              const SizedBox(height: 4),
              Text(
                assigned.isEmpty
                    ? trLang(widget.lang, 'Not assigned to any vehicle.', 'किसी वाहन पर नियुक्त नहीं।', 'कोणत्याही वाहनावर नेमलेले नाही.')
                    : assigned.map((v) => '${strOf(v, ['vehicleType', 'type'])} · ${strOf(v, ['registrationNo', 'registrationNumber'])}').join('\n'),
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // VEHICLE FORM (add / edit)
  // ==========================================
  void _showVehicleForm({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final regCtrl = TextEditingController(text: strOf(existing ?? {}, ['registrationNo', 'registrationNumber']));
    final capacityCtrl = TextEditingController(
        text: numOf(existing ?? {}, ['capacityTonnes', 'capacity'])?.toString() ?? '');
    final perKmCtrl = TextEditingController(text: numOf(existing ?? {}, ['perKmRate'])?.toString() ?? '');
    final driverNameCtrl = TextEditingController(text: strOf(existing ?? {}, ['driverName']));
    final driverPhoneCtrl = TextEditingController(text: strOf(existing ?? {}, ['driverPhone']));
    final savedType = strOf(existing ?? {}, ['vehicleType', 'type']);
    // 2026-12-25 (user request): "Other" lets the transporter type their own
    // vehicle type. A stored custom type (not in the list) pre-selects Other
    // with the saved value in the free-text box.
    final customTypeCtrl = TextEditingController(
        text: savedType.isNotEmpty && !_vehicleTypes.contains(savedType) ? savedType : '');
    var dropdownType =
        savedType.isNotEmpty && !_vehicleTypes.contains(savedType) ? _otherType : savedType;
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdit
                ? trLang(widget.lang, 'Edit vehicle', 'वाहन संपादित करें', 'वाहन सुधारा')
                : trLang(widget.lang, 'Add vehicle', 'वाहन जोड़ें', 'वाहन जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: dropdownType.isEmpty ? null : dropdownType,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Vehicle type', 'वाहन प्रकार', 'वाहन प्रकार')),
                  items: [
                    for (final t in _vehicleTypes)
                      DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))),
                    DropdownMenuItem(
                      value: _otherType,
                      child: Text(
                        trLang(widget.lang, 'Other (type your own)', 'अन्य (खुद लिखें)', 'इतर (स्वतः लिहा)'),
                        style: GoogleFonts.inter(fontSize: 12),
                      ),
                    ),
                  ],
                  onChanged: (v) => setDlg(() => dropdownType = v ?? dropdownType),
                ),
                if (dropdownType == _otherType) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: customTypeCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Your vehicle type *', 'आपका वाहन प्रकार *', 'तुमचे वाहन प्रकार *'),
                      icon: Icons.edit_outlined,
                      hint: trLang(widget.lang, 'e.g. Tempo Traveller', 'जैसे टेम्पो ट्रैवेलर', 'उदा. टेम्पो ट्रॅव्हेलर'),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: regCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Registration no. (RC)', 'पंजीकरण संख्या (RC)', 'नोंदणी क्रमांक (RC)'),
                    icon: Icons.pin_outlined,
                    hint: 'MH 12 AB 1234',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: capacityCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Capacity (tonnes)', 'क्षमता (टन)', 'क्षमता (टन)'),
                    icon: Icons.scale_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: perKmCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Per-km rate (₹, optional)', 'प्रति-किमी दर (₹, वैकल्पिक)', 'प्रति-किमी दर (₹, ऐच्छिक)'),
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: driverNameCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Driver name (optional)', 'ड्राइवर का नाम (वैकल्पिक)', 'चालकाचे नाव (ऐच्छिक)'),
                    icon: Icons.badge_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: driverPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Driver phone (optional)', 'ड्राइवर फ़ोन (वैकल्पिक)', 'चालक फोन (ऐच्छिक)'),
                    icon: Icons.phone_outlined,
                  ),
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
                      final vehicleType = dropdownType == _otherType
                          ? customTypeCtrl.text.trim()
                          : dropdownType;
                      if (dropdownType.isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Select the vehicle type.', 'वाहन प्रकार चुनें।', 'वाहन प्रकार निवडा.'));
                        return;
                      }
                      if (vehicleType.isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter your vehicle type.', 'अपना वाहन प्रकार लिखें।', 'तुमचे वाहन प्रकार लिहा.'));
                        return;
                      }
                      if (regCtrl.text.trim().length < 4) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the registration number.', 'पंजीकरण संख्या दर्ज करें।', 'नोंदणी क्रमांक टाका.'));
                        return;
                      }
                      final capacity = num.tryParse(capacityCtrl.text.trim());
                      if (capacity == null || capacity <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter capacity in tonnes.', 'क्षमता (टन) दर्ज करें।', 'क्षमता (टन) टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'vehicleType': vehicleType,
                          'registrationNo': regCtrl.text.trim().toUpperCase(),
                          'capacityTonnes': capacity,
                        };
                        final perKm = num.tryParse(perKmCtrl.text.trim());
                        if (perKm != null && perKm > 0) payload['perKmRate'] = perKm;
                        if (driverNameCtrl.text.trim().isNotEmpty) payload['driverName'] = driverNameCtrl.text.trim();
                        if (driverPhoneCtrl.text.trim().isNotEmpty) payload['driverPhone'] = driverPhoneCtrl.text.trim();
                        await ApiService.saveTransportVehicle(
                          payload,
                          vehicleId: isEdit ? strOf(existing, ['id', 'vehicleId']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            isEdit
                                ? trLang(widget.lang, 'Vehicle updated.', 'वाहन अपडेट हुआ।', 'वाहन अपडेट झाले.')
                                : trLang(widget.lang, 'Vehicle added to fleet.', 'वाहन फ़्लीट में जोड़ा गया।', 'वाहन फ्लीटमध्ये जोडले.'),
                            _accent,
                          );
                        }
                        await _load();
                        // New vehicle → offer to add a driver for it right away.
                        if (!isEdit && mounted) {
                          final reg = regCtrl.text.trim().toUpperCase();
                          final created = _vehicles.where((v) =>
                              strOf(v, ['registrationNo', 'registrationNumber']) == reg);
                          if (created.isNotEmpty) {
                            _promptAddDriverFor(reg, strOf(created.first, ['id', 'vehicleId']));
                          }
                        }
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, isEdit ? 'Save' : 'Add', isEdit ? 'सहेजें' : 'जोड़ें', isEdit ? 'जतन करा' : 'जोडा')),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // AVAILABILITY (next-7-days date picker → PUT availableDates)
  // ==========================================
  void _showAvailability(String vehicleId) {
    final today = DateTime.now();
    final days = List.generate(7, (i) => today.add(Duration(days: i)));
    final selected = <String>{
      for (final d in days) DateTime(d.year, d.month, d.day).toIso8601String().substring(0, 10),
    };
    var busy = false;
    String? error;

    // 2026-12-24 (user request): each chip shows the WEEKDAY on top and the
    // FULL date below — no more bare DD-MM that forces the user to guess
    // the year.
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    String fmtFull(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Available dates', 'उपलब्ध तिथियाँ', 'उपलब्ध तारखा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                trLang(widget.lang, 'Pick the days this vehicle is free for loads.',
                    'वे दिन चुनें जब यह वाहन लोड के लिए खाली है।', 'ते दिवस निवडा जेव्हा हे वाहन लोडसाठी मोकळे आहे.'),
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in days)
                    InkWell(
                      onTap: () {
                        final key = d.toIso8601String().substring(0, 10);
                        setDlg(() => selected.contains(key) ? selected.remove(key) : selected.add(key));
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: selected.contains(d.toIso8601String().substring(0, 10))
                              ? _accent
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected.contains(d.toIso8601String().substring(0, 10))
                                ? _accent
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              weekdays[d.weekday - 1],
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: selected.contains(d.toIso8601String().substring(0, 10))
                                    ? Colors.white.withValues(alpha: 0.85)
                                    : const Color(0xFF94A3B8),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              fmtFull(d),
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: selected.contains(d.toIso8601String().substring(0, 10))
                                    ? Colors.white
                                    : const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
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
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final sorted = selected.toList()..sort();
                        await ApiService.setTransportVehicleAvailability(vehicleId, sorted);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Availability saved (${selected.length} days).',
                                'उपलब्धता सहेजी गई (${selected.length} दिन।)', 'उपलब्धता जतन झाली (${selected.length} दिवस.)'),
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

  void _confirmDeleteVehicle(String vehicleId, String reg) {
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Remove vehicle?', 'वाहन हटाएं?', 'वाहन काढायचे?'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Text(
            trLang(widget.lang, '$reg will be removed from your fleet.', '$reg आपकी फ़्लीट से हटाया जाएगा।',
                '$reg तुमच्या फ्लीटमधून काढले जाईल.'),
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.deleteTransportVehicle(vehicleId);
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (mounted) {
                          farmerToast(context, e.message, Colors.red.shade700);
                        }
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                      }
                    },
              child: Text(trLang(widget.lang, 'Remove', 'हटाएं', 'काढा')),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DRIVER FORM — name, mobile, driving-licence upload (optional)
  // [vehicleId]: opened from a vehicle card / post-add prompt → the new
  // driver is auto-assigned to that vehicle on save.
  // ==========================================
  void _showDriverForm({String? vehicleId, String? vehicleReg}) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final licenceNoCtrl = TextEditingController();
    var busy = false;
    String? error;
    String? licenceUrl;
    var uploading = false;

    Future<void> pickLicence(StateSetter setSheet) async {
      setSheet(() => uploading = true);
      try {
        final picked = await ImagePicker().pickImage(
            source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
        if (picked == null) {
          setSheet(() => uploading = false);
          return;
        }
        final bytes = await picked.readAsBytes();
        final url = await ApiService.uploadAvatarImage(
            bytes: bytes, filename: picked.name);
        licenceUrl = url;
        setSheet(() => uploading = false);
      } catch (e) {
        setSheet(() => uploading = false);
        if (mounted) {
          farmerToast(
            context,
            e is ApiException ? e.message : trLang(widget.lang, 'Licence upload failed — please try again.', 'लाइसेंस अपलोड विफल — पुनः प्रयास करें।', 'परवाना अपलोड अयशस्वी — पुन्हा प्रयत्न करा.'),
            Colors.red.shade700,
          );
        }
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            vehicleReg != null
                ? trLang(widget.lang, 'Add driver for $vehicleReg', '$vehicleReg के लिए ड्राइवर जोड़ें', '$vehicleReg साठी चालक जोडा')
                : trLang(widget.lang, 'Add driver', 'ड्राइवर जोड़ें', 'चालक जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Driver name', 'ड्राइवर का नाम', 'चालकाचे नाव'),
                      icon: Icons.badge_outlined),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Mobile phone', 'मोबाइल फ़ोन', 'मोबाइल फोन'),
                      icon: Icons.phone_outlined),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: licenceNoCtrl,
                  decoration: farmerInputDeco(
                      trLang(widget.lang, 'Driving licence no. (optional)', 'ड्राइविंग लाइसेंस नंबर (वैकल्पिक)', 'ड्रायव्हिंग परवाना क्रमांक (ऐच्छिक)'),
                      icon: Icons.credit_card_outlined),
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: uploading ? null : () => pickLicence(setSheet),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                    decoration: BoxDecoration(
                      color: licenceUrl != null ? const Color(0xFFE8F5E9) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: licenceUrl != null ? const Color(0xFF81C784) : const Color(0xFFCBD5E1)),
                    ),
                    child: Row(
                      children: [
                        uploading
                            ? const SizedBox(
                                width: 16, height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0288D1)))
                            : Icon(
                                licenceUrl != null ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                                size: 17,
                                color: licenceUrl != null ? const Color(0xFF2E7D32) : _accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            uploading
                                ? trLang(widget.lang, 'Uploading licence…', 'लाइसेंस अपलोड हो रहा है…', 'परवाना अपलोड होत आहे…')
                                : licenceUrl != null
                                    ? trLang(widget.lang, 'Licence photo uploaded', 'लाइसेंस फोटो अपलोड हुआ', 'परवाना फोटो अपलोड झाला')
                                    : trLang(widget.lang, 'Upload driving licence photo (optional)', 'ड्राइविंग लाइसेंस फोटो अपलोड करें (वैकल्पिक)', 'ड्रायव्हिंग परवाना फोटो अपलोड करा (ऐच्छिक)'),
                            style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: licenceUrl != null ? const Color(0xFF2E7D32) : const Color(0xFF475569)),
                          ),
                        ),
                      ],
                    ),
                  ),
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
                      if (nameCtrl.text.trim().isEmpty) {
                        setSheet(() => error = trLang(
                            widget.lang, 'Enter the driver name.', 'ड्राइवर का नाम दर्ज करें।', 'चालकाचे नाव टाका.'));
                        return;
                      }
                      if (phoneCtrl.text.trim().isEmpty) {
                        setSheet(() => error = trLang(
                            widget.lang, 'Enter the mobile phone.', 'मोबाइल फ़ोन दर्ज करें।', 'मोबाइल फोन टाका.'));
                        return;
                      }
                      setSheet(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final created = await ApiService.addTransportDriver(
                          nameCtrl.text.trim(),
                          phone: phoneCtrl.text.trim(),
                        );
                        final did = strOf(created, ['id']);
                        // Licence can't be persisted on the driver record
                        // (transporters can't edit drivers server-side) — keep
                        // it device-local and copy the photo onto the vehicle
                        // assignment below.
                        if (licenceUrl != null || licenceNoCtrl.text.trim().isNotEmpty) {
                          await DriverLicenceStore.put(
                            did,
                            url: licenceUrl,
                            number: licenceNoCtrl.text.trim(),
                          );
                        }
                        // Auto-assign when the form was opened for a vehicle.
                        if (vehicleId != null && vehicleId.isNotEmpty) {
                          await ApiService.assignTransportVehicleDriver(
                            vehicleId,
                            driverName: nameCtrl.text.trim(),
                            driverPhone: phoneCtrl.text.trim(),
                            driverLicense: licenceUrl ?? '',
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            vehicleId != null
                                ? trLang(widget.lang, 'Driver added and assigned.', 'ड्राइवर जोड़ा और नियुक्त हुआ।', 'चालक जोडला व नेमला.')
                                : trLang(widget.lang, 'Driver added.', 'ड्राइवर जोड़ा गया।', 'चालक जोडला.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setSheet(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Add', 'जोड़ें', 'जोडा')),
            ),
          ],
        ),
      ),
    );
  }
}
