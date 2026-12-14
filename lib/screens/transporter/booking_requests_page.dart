// ==========================================================================
// TRANSPORTER PAGE (docs/06, phase 2 + web inbox parity 2026-12-14) —
// Booking Requests (web /transporter/inbox — JobInboxView).
// "Farmer Booking Requests (N)" with the filter bar (Crop · Pickup contains ·
// Drop contains · All vehicle types · date · Urgent only · Filter / Reset),
// the verbatim empty-state trio, Accept / Reject(reason) / chat actions, and
// the Load Templates section (save a regular lane, one-tap re-post).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';

class TransporterBookingRequestsPage extends StatefulWidget {
  final String lang;
  const TransporterBookingRequestsPage({super.key, this.lang = 'en'});

  @override
  State<TransporterBookingRequestsPage> createState() => _TransporterBookingRequestsPageState();
}

class _TransporterBookingRequestsPageState extends State<TransporterBookingRequestsPage> {
  static const Color _accent = Color(0xFF0288D1);

  bool _loading = true;
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _catalog = [];
  List<Map<String, dynamic>> _templates = [];
  String? _busyId;

  // Filter bar state (web JobInboxView reqFilters — applied on Filter tap).
  final _cropCtrl = TextEditingController();
  final _pickupCtrl = TextEditingController();
  final _dropCtrl = TextEditingController();
  String _vehicleType = '';
  DateTime? _date;
  bool _urgentOnly = false;

  String _appliedCrop = '';
  String _appliedPickup = '';
  String _appliedDrop = '';
  String _appliedVehicleType = '';
  DateTime? _appliedDate;
  bool _appliedUrgentOnly = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cropCtrl.dispose();
    _pickupCtrl.dispose();
    _dropCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTransportLoads(),
      ApiService.getTransportVehicleCatalog(),
      ApiService.getTransportLoadTemplates(),
    ]);
    if (!mounted) return;
    setState(() {
      _requests = results[0];
      _catalog = results[1];
      _templates = results[2];
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _visible {
    return _requests.where((r) {
      if (_appliedCrop.isNotEmpty &&
          !strOf(r, ['commodity', 'crop']).toLowerCase().contains(_appliedCrop.toLowerCase())) {
        return false;
      }
      if (_appliedPickup.isNotEmpty &&
          !strOf(r, ['pickup', 'pickupLocation', 'from'])
              .toLowerCase()
              .contains(_appliedPickup.toLowerCase())) {
        return false;
      }
      if (_appliedDrop.isNotEmpty &&
          !strOf(r, ['drop', 'dropLocation', 'to']).toLowerCase().contains(_appliedDrop.toLowerCase())) {
        return false;
      }
      if (_appliedVehicleType.isNotEmpty &&
          strOf(r, ['vehicleType', 'preferredVehicleType']).toLowerCase() !=
              _appliedVehicleType.toLowerCase()) {
        return false;
      }
      if (_appliedDate != null) {
        final d = DateTime.tryParse(strOf(r, ['pickupDate', 'date', 'neededBy']));
        if (d == null ||
            d.year != _appliedDate!.year ||
            d.month != _appliedDate!.month ||
            d.day != _appliedDate!.day) {
          return false;
        }
      }
      if (_appliedUrgentOnly && r['isUrgent'] != true && r['urgent'] != true) {
        return false;
      }
      return true;
    }).toList();
  }

  void _applyFilters() {
    setState(() {
      _appliedCrop = _cropCtrl.text.trim();
      _appliedPickup = _pickupCtrl.text.trim();
      _appliedDrop = _dropCtrl.text.trim();
      _appliedVehicleType = _vehicleType;
      _appliedDate = _date;
      _appliedUrgentOnly = _urgentOnly;
    });
  }

  void _resetFilters() {
    _cropCtrl.clear();
    _pickupCtrl.clear();
    _dropCtrl.clear();
    setState(() {
      _vehicleType = '';
      _date = null;
      _urgentOnly = false;
      _appliedCrop = '';
      _appliedPickup = '';
      _appliedDrop = '';
      _appliedVehicleType = '';
      _appliedDate = null;
      _appliedUrgentOnly = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final vehicleTypes = _catalog
        .map((v) => strOf(v, ['type', 'vehicleType']).trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();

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
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.local_shipping_outlined, size: 15, color: _accent),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${trLang(widget.lang, 'Farmer Booking Requests', 'किसान बुकिंग अनुरोध', 'शेतकरी बुकिंग विनंत्या')} (${_visible.length})',
                                  style: GoogleFonts.inter(
                                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildFilterBar(vehicleTypes),
                          const SizedBox(height: 10),
                          if (_visible.isEmpty)
                            farmerCard(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 22),
                                child: Column(
                                  children: [
                                    Icon(Icons.inbox_rounded, size: 34, color: _accent.withValues(alpha: 0.35)),
                                    const SizedBox(height: 8),
                                    Text(
                                      trLang(
                                        widget.lang,
                                        'No farmer booking requests match these filters right now.',
                                        'इन फ़िल्टर से मेल खाता कोई किसान बुकिंग अनुरोध अभी नहीं है।',
                                        'या फिल्टरशी जुळणारी कोणतीही शेतकरी बुकिंग विनंती सध्या नाही.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF64748B)),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      trLang(widget.lang, 'Inbox zero', 'इनबॉक्स खाली', 'इनबॉक्स रिकामा'),
                                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      trLang(
                                        widget.lang,
                                        'New booking requests from farmers will appear here for accept/reject.',
                                        'किसानों के नए बुकिंग अनुरोध यहाँ स्वीकार/अस्वीकार हेतु दिखेंगे।',
                                        'शेतकऱ्यांच्या नवीन बुकिंग विनंत्या येथे स्वीकार/नकारासाठी दिसतील.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            for (final r in _visible) _buildRequestCard(r),
                          const SizedBox(height: 16),
                          _buildTemplatesSection(),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(List<String> vehicleTypes) {
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cropCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Crop', 'फसल', 'पीक'),
                    icon: Icons.inventory_2_outlined,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _pickupCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Pickup contains', 'पिकअप में शामिल', 'पिकअपमध्ये समाविष्ट'),
                    icon: Icons.location_on_outlined,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _dropCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Drop contains', 'ड्रॉप में शामिल', 'ड्रॉपमध्ये समाविष्ट'),
                    icon: Icons.location_off_outlined,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _vehicleType.isEmpty ? null : _vehicleType,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'All vehicle types', 'सभी वाहन प्रकार', 'सर्व वाहन प्रकार'),
                    icon: Icons.local_shipping_outlined,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text(trLang(widget.lang, 'Any suitable vehicle', 'कोई भी उपयुक्त वाहन', 'कोणतेही योग्य वाहन'),
                          style: GoogleFonts.inter(fontSize: 12)),
                    ),
                    for (final t in vehicleTypes)
                      DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))),
                  ],
                  onChanged: (v) => setState(() => _vehicleType = v ?? ''),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                  child: InputDecorator(
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Date', 'तिथि', 'तारीख'),
                      icon: Icons.event_outlined,
                    ),
                    child: Text(
                      _date == null
                          ? 'mm/dd/yyyy'
                          : '${_date!.month.toString().padLeft(2, '0')}/${_date!.day.toString().padLeft(2, '0')}/${_date!.year}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: _date == null ? const Color(0xFF94A3B8) : const Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Checkbox(
                      value: _urgentOnly,
                      activeColor: _accent,
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => setState(() => _urgentOnly = v ?? false),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _urgentOnly = !_urgentOnly),
                        child: Text(
                          trLang(widget.lang, 'Urgent only', 'केवल तुरंत', 'फक्त तातडीचे'),
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF334155)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: _applyFilters,
                  icon: const Icon(Icons.filter_alt_rounded, size: 16),
                  label: Text(
                    trLang(widget.lang, 'Filter', 'फ़िल्टर', 'फिल्टर'),
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF64748B),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: _resetFilters,
                  icon: const Icon(Icons.restart_alt_rounded, size: 16),
                  label: Text(
                    trLang(widget.lang, 'Reset', 'रीसेट', 'रीसेट'),
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'loadId']);
    final pickup = strOf(r, ['pickup', 'pickupLocation', 'from'], '—');
    final drop = strOf(r, ['drop', 'dropLocation', 'to'], '—');
    final farmer = strOf(r, ['farmerName', 'farmer', 'userName', 'bookedBy']);
    final date = strOf(r, ['pickupDate', 'date', 'neededBy']);
    final commodity = strOf(r, ['commodity', 'crop']);
    final weight = numOf(r, ['weightQuintals', 'quantityQuintals']);
    final fare = numOf(r, ['targetFareRupees', 'targetFare', 'fareRupees']);
    final distance = numOf(r, ['distanceKm', 'distance']);
    final vehicleType = strOf(r, ['vehicleType', 'preferredVehicleType']);
    final urgent = r['isUrgent'] == true || r['urgent'] == true;
    final direct = r['directRequest'] == true || r['isDirect'] == true;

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
                  style: GoogleFonts.inter(
                      fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (urgent)
                farmerStatusChip(
                  trLang(widget.lang, 'Urgent', 'तुरंत', 'तातडीचे'),
                  const Color(0xFFB91C1C),
                ),
              if (direct)
                farmerStatusChip(
                  trLang(widget.lang, 'Direct request', 'सीधा अनुरोध', 'थेट विनंती'),
                  const Color(0xFF7C3AED),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (farmer.isNotEmpty) _infoChip(Icons.person_outline_rounded, farmer),
              if (date.isNotEmpty) _infoChip(Icons.event_rounded, date),
              if (commodity.isNotEmpty)
                _infoChip(Icons.inventory_2_outlined,
                    '$commodity${weight != null ? ' · ${weight.toStringAsFixed(weight % 1 == 0 ? 0 : 1)} q' : ''}'),
              if (vehicleType.isNotEmpty) _infoChip(Icons.local_shipping_outlined, vehicleType),
              if (distance != null) _infoChip(Icons.route_rounded, '${distance.round()} km'),
              if (fare != null) _infoChip(Icons.currency_rupee_rounded, '₹${fare.round()}'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            trLang(widget.lang, 'Chat unlocks after you accept', 'स्वीकार के बाद चैट खुलेगी',
                'स्वीकारल्यावर चॅट उघडेल'),
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade600,
                    side: BorderSide(color: Colors.red.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: _busyId == id ? null : () => _showRejectDialog(id),
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Reject', 'अस्वीकार', 'नाकारा'),
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: _busyId == id
                      ? null
                      : () => _showAcceptSheet(r),
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Accept Job', 'काम स्वीकारें', 'काम स्वीकारा'),
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTemplatesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.bookmark_border_rounded, size: 15, color: _accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                trLang(widget.lang, 'Load Templates', 'लोड टेम्पलेट्स', 'लोड टेम्पलेट्स'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
              ),
            ),
            GestureDetector(
              onTap: _showNewTemplateSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_rounded, size: 14, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      trLang(widget.lang, 'New Template', 'नया टेम्पलेट', 'नवीन टेम्पलेट'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          trLang(
            widget.lang,
            'Save a regular lane once and re-post it as a fresh load in one tap.',
            'नियमित मार्ग एक बार सहेजें और एक टैप में नया लोड पोस्ट करें।',
            'नियमित मार्ग एकदा जतन करा आणि एका टॅपमध्ये नवीन लोड पोस्ट करा.',
          ),
          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
        ),
        const SizedBox(height: 8),
        if (_templates.isEmpty)
          farmerCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  trLang(widget.lang, 'No templates yet — save your frequent routes here.',
                      'अभी कोई टेम्पलेट नहीं — अपने नियमित मार्ग यहाँ सहेजें।',
                      'अजून कोणतेही टेम्पलेट नाही — तुमचे नियमित मार्ग येथे जतन करा.'),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                ),
              ),
            ),
          )
        else
          for (final t in _templates) _buildTemplateCard(t),
      ],
    );
  }

  Widget _buildTemplateCard(Map<String, dynamic> t) {
    final id = strOf(t, ['id', 'templateId']);
    final name = strOf(t, ['name'], '—');
    final pickup = strOf(t, ['pickupLocation', 'pickup']);
    final drop = strOf(t, ['dropLocation', 'drop']);
    final fare = numOf(t, ['targetFare', 'usualFareRupees']);
    final crop = strOf(t, ['crop']);
    final weight = numOf(t, ['quantityQuintals', 'weightQuintals']);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Row(
        children: [
          Icon(Icons.bookmark_rounded, size: 16, color: _accent.withValues(alpha: 0.7)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  [
                    if (pickup.isNotEmpty && drop.isNotEmpty) '$pickup ➔ $drop',
                    if (crop.isNotEmpty) crop,
                    if (weight != null) '${weight.toStringAsFixed(weight % 1 == 0 ? 0 : 1)} q',
                    if (fare != null) '₹${fare.round()}',
                  ].join(' · '),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: trLang(widget.lang, 'Re-post as a fresh load', 'नया लोड के रूप में पोस्ट करें',
                'नवीन लोड म्हणून पोस्ट करा'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.refresh_rounded, size: 18, color: _accent),
            onPressed: _busyId == id
                ? null
                : () => _act(id, () => ApiService.repeatTransportLoadTemplate(id),
                    trLang(widget.lang, 'Template re-posted as a fresh load.', 'टेम्पलेट नए लोड के रूप में पोस्ट हुआ।', 'टेम्पलेट नवीन लोड म्हणून पोस्ट झाले.')),
          ),
          IconButton(
            tooltip: trLang(widget.lang, 'Delete template', 'टेम्पलेट हटाएँ', 'टेम्पलेट हटवा'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red.shade300),
            onPressed: _busyId == id
                ? null
                : () => _act(id, () => ApiService.deleteTransportLoadTemplate(id),
                    trLang(widget.lang, 'Template deleted.', 'टेम्पलेट हटाया गया।', 'टेम्पलेट हटवले.')),
          ),
        ],
      ),
    );
  }

  void _showNewTemplateSheet() {
    final nameCtrl = TextEditingController();
    final pickupCtrl = TextEditingController();
    final dropCtrl = TextEditingController();
    final cropCtrl = TextEditingController();
    final weightCtrl = TextEditingController();
    final fareCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String vehicleType = '';
    String packaging = 'Gunny Bags';
    var busy = false;
    String? error;
    final vehicleTypes = _catalog
        .map((v) => strOf(v, ['type', 'vehicleType']).trim())
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  trLang(widget.lang, 'New Template', 'नया टेम्पलेट', 'नवीन टेम्पलेट'),
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Template name *', 'टेम्पलेट नाम *', 'टेम्पलेट नाव *'),
                    icon: Icons.bookmark_border_rounded,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: pickupCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Pickup *', 'पिकअप *', 'पिकअप *'),
                    icon: Icons.location_on_outlined,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: dropCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Drop *', 'ड्रॉप *', 'ड्रॉप *'),
                    icon: Icons.location_off_outlined,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cropCtrl,
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Crop (optional)', 'फसल (वैकल्पिक)', 'पीक (ऐच्छिक)'),
                          icon: Icons.inventory_2_outlined,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: weightCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Weight (quintals)', 'वज़न (क्विंटल)', 'वजन (क्विंटल)'),
                          icon: Icons.scale_rounded,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: fareCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Usual fare (₹)', 'सामान्य किराया (₹)', 'सामान्य भाडे (₹)'),
                          icon: Icons.currency_rupee_rounded,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: vehicleType.isEmpty ? null : vehicleType,
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Vehicle type', 'वाहन प्रकार', 'वाहन प्रकार'),
                          icon: Icons.local_shipping_outlined,
                        ),
                        items: [
                          for (final t in vehicleTypes)
                            DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))),
                        ],
                        onChanged: (v) => setSheet(() => vehicleType = v ?? ''),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: packaging,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Packaging', 'पैकेजिंग', 'पॅकेजिंग'),
                    icon: Icons.inventory_outlined,
                  ),
                  items: [
                    for (final p in ['Gunny Bags', 'Crates', 'Bulk', 'Packed'])
                      DropdownMenuItem(value: p, child: Text(p, style: GoogleFonts.inter(fontSize: 12))),
                  ],
                  onChanged: (v) => setSheet(() => packaging = v ?? 'Gunny Bags'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Notes (optional)', 'टिप्पणी (वैकल्पिक)', 'टीप (ऐच्छिक)'),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            if (nameCtrl.text.trim().isEmpty ||
                                pickupCtrl.text.trim().isEmpty ||
                                dropCtrl.text.trim().isEmpty) {
                              setSheet(() => error = trLang(
                                  widget.lang, 'Name, pickup and drop are required.',
                                  'नाम, पिकअप और ड्रॉप आवश्यक हैं।', 'नाव, पिकअप व ड्रॉप आवश्यक आहे.'));
                              return;
                            }
                            setSheet(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              final payload = <String, dynamic>{
                                'name': nameCtrl.text.trim(),
                                'pickupLocation': pickupCtrl.text.trim(),
                                'dropLocation': dropCtrl.text.trim(),
                                'packaging': packaging,
                              };
                              if (cropCtrl.text.trim().isNotEmpty) payload['crop'] = cropCtrl.text.trim();
                              final weight = num.tryParse(weightCtrl.text.trim());
                              if (weight != null) payload['quantityQuintals'] = weight;
                              final fare = num.tryParse(fareCtrl.text.trim());
                              if (fare != null) payload['targetFare'] = fare;
                              if (vehicleType.isNotEmpty) payload['preferredVehicleType'] = vehicleType;
                              if (notesCtrl.text.trim().isNotEmpty) payload['notes'] = notesCtrl.text.trim();
                              await ApiService.createTransportLoadTemplate(payload);
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                farmerToast(
                                  context,
                                  trLang(widget.lang, 'Template saved.', 'टेम्पलेट सहेजा गया।', 'टेम्पलेट जतन केले.'),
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
                    child: busy
                        ? const SizedBox(
                            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(
                            trLang(widget.lang, 'Save Template', 'टेम्पलेट सहेजें', 'टेम्पलेट जतन करा'),
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
                child: const Icon(Icons.assignment_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Booking Requests', 'बुकिंग अनुरोध', 'बुकिंग विनंत्या'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Farmer requests — filter, accept or reject',
                          'किसान अनुरोध — फ़िल्टर, स्वीकार या अस्वीकार',
                          'शेतकरी विनंत्या — फिल्टर, स्वीकार किंवा नाकार'),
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

  Widget _infoChip(IconData icon, String text) {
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
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF01579B))),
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

  void _showAcceptSheet(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'loadId']);
    final farmer = strOf(r, ['farmerName', 'farmer', 'userName', 'bookedBy']);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  trLang(widget.lang, 'Accept Job', 'काम स्वीकारें', 'काम स्वीकारा'),
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                leading: Icon(Icons.chat_bubble_outline_rounded, color: _accent),
                title: Text(trLang(widget.lang, 'Chat with farmer', 'किसान से चैट', 'शेतकऱ्याशी चॅट'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  trLang(widget.lang, 'Chat unlocks after you accept', 'स्वीकार के बाद चैट खुलेगी',
                      'स्वीकारल्यावर चॅट उघडेल'),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  if (farmer.isNotEmpty) _openBookingChat(id, farmer);
                },
              ),
              ListTile(
                leading: Icon(Icons.check_circle_outline_rounded, color: _accent),
                title: Text(trLang(widget.lang, 'Accept & open trip', 'स्वीकारें और ट्रिप खोलें', 'स्वीकारा आणि ट्रिप उघडा'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  trLang(widget.lang, 'Confirms the booking and starts trip management.',
                      'बुकिंग पक्की करता है और ट्रिप प्रबंधन शुरू करता है।',
                      'बुकिंग निश्चित करतो आणि ट्रिप व्यवस्थापन सुरू करतो.'),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _act(id, () => ApiService.acceptTransportBooking(id),
                      trLang(widget.lang, 'Booking accepted.', 'बुकिंग स्वीकारी।', 'बुकिंग स्वीकारली.'));
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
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
          title: Text(trLang(widget.lang, 'Confirm Reject', 'अस्वीकार पक्का करें', 'नकार निश्चित करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Reason (required)', 'कारण (आवश्यक)', 'कारण (आवश्यक)'),
                  hint: trLang(widget.lang, 'Vehicle busy, rate too low…', 'वाहन व्यस्त, दर कम…', 'वाहन व्यस्त, दर कमी…'),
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
                        await ApiService.rejectTransportBooking(bookingId, reasonCtrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Booking rejected.', 'बुकिंग अस्वीकारित।', 'बुकिंग नाकारली.'),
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

  Future<void> _openBookingChat(String bookingId, String farmerName) async {
    setState(() => _busyId = bookingId);
    try {
      final room = await ApiService.openBookingChatRoom(bookingId);
      if (!mounted) return;
      final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (roomId.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat is unavailable for this booking yet.',
              'इस बुकिंग के लिए चैट अभी उपलब्ध नहीं है।', 'या बुकिंगसाठी चॅट अजून उपलब्ध नाही.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(roomId: roomId, title: farmerName),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }
}
