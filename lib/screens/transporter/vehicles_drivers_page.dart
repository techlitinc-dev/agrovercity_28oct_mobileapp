// ==========================================================================
// TRANSPORTER PAGE (docs/06) — Vehicles and Drivers
// Web parity: /transporter/fleet — vehicle cards (number-plate chip,
// capacity, availability, driver row) + fleet drivers. API: /v1/transport/
// vehicles/my|POST|PUT|DELETE, .../availability (availableDates),
// .../calendar, /v1/transport/drivers.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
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
  String? _busyId;
  String? _loadError;

  static const _vehicleTypes = [
    'Tata Ace', 'Pickup / Bolero', 'Mini Truck 3.5T', 'Truck 10T',
    'Truck 16T', 'Tractor + Trolley', 'Tractor Trailer', 'Container 19T',
  ];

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
    ]);
    if (!mounted) return;
    setState(() {
      _vehicles = results[0];
      _drivers = results[1];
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
              ],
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
    final name = strOf(d, ['name'], '—');
    final phone = strOf(d, ['phone']);
    return farmerCard(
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
              ],
            ),
          ),
          IconButton(
            onPressed: phone.isEmpty
                ? null
                : () async {
                    // Driver cards are managed via the fleet; the server has
                    // no driver DELETE on the user side — show info instead.
                    farmerToast(
                      context,
                      trLang(widget.lang, 'Driver editing is managed by the fleet admin.',
                          'ड्राइवर संपादन फ़्लीट एडमिन द्वारा होता है।', 'चालक संपादन फ्लीट ॲडमिनकडून होते.'),
                      _accent,
                    );
                  },
            icon: const Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFF94A3B8)),
          ),
        ],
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
    var vehicleType = strOf(existing ?? {}, ['vehicleType', 'type']);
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
                  initialValue: vehicleType.isEmpty ? null : vehicleType,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Vehicle type', 'वाहन प्रकार', 'वाहन प्रकार')),
                  items: _vehicleTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => vehicleType = v ?? vehicleType,
                ),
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
                      if (vehicleType.isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Select the vehicle type.', 'वाहन प्रकार चुनें।', 'वाहन प्रकार निवडा.'));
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

    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}';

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
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                        child: Text(
                          fmt(d),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected.contains(d.toIso8601String().substring(0, 10))
                                ? Colors.white
                                : const Color(0xFF475569),
                          ),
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
  // DRIVER FORM
  // ==========================================
  void _showDriverForm() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Add driver', 'ड्राइवर जोड़ें', 'चालक जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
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
                decoration: farmerInputDeco(trLang(widget.lang, 'Phone (optional)', 'फ़ोन (वैकल्पिक)', 'फोन (ऐच्छिक)'),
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
                        await ApiService.addTransportDriver(nameCtrl.text.trim(),
                            phone: phoneCtrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Driver added.', 'ड्राइवर जोड़ा गया।', 'चालक जोडला.'),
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
              child: Text(trLang(widget.lang, 'Add', 'जोड़ें', 'जोडा')),
            ),
          ],
        ),
      ),
    );
  }
}
