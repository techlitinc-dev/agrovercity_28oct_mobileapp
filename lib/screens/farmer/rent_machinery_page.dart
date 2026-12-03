// ==========================================================================
// FARMER PAGE (docs/02) — Rent Machinery, web `/farmer/equipment` parity
// Find Equipment (search/type/operator/district/date/sort toolbar + machine
// cards) and My Requests (All · Pending · Accepted / Upcoming · Completed ·
// Declined / Cancelled status chips).
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import 'farmer_page_common.dart';

final List<Map<String, dynamic>> _localEquipmentBookings = [];

/// Web OPERATOR_LABEL verbatim (EquipmentRentalView.tsx).
const _kOperatorLabels = {
  'withOperator': 'With operator',
  'withoutOperator': 'Without operator',
  'both': 'Operator optional',
};

/// Web request-status grouping verbatim.
const _kReqTabs = [
  ('all', 'All'),
  ('pending', 'Pending'),
  ('upcoming', 'Accepted / Upcoming'),
  ('completed', 'Completed'),
  ('closed', 'Declined / Cancelled'),
];

const _kReqStatusMap = {
  'pending': ['pending', 'requested'],
  'upcoming': ['booked', 'in_progress', 'confirmed'],
  'completed': ['completed'],
  'closed': ['rejected', 'cancelled', 'declined'],
};

/// Web SORTS verbatim.
const _kSorts = [
  ('latest', 'Latest'),
  ('rateAsc', 'Rate: low → high'),
  ('rateDesc', 'Rate: high → low'),
  ('available', 'Next available'),
];

class RentMachineryPage extends StatefulWidget {
  final String lang;
  const RentMachineryPage({super.key, this.lang = 'en'});

  @override
  State<RentMachineryPage> createState() => _RentMachineryPageState();
}

class _RentMachineryPageState extends State<RentMachineryPage> {
  static const Color _accent = Color(0xFF6D28D9);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _machines = [];
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _demandPosts = [];
  bool _usingSample = false;
  String _typeFilter = '';
  String _operatorFilter = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _districtCtrl = TextEditingController();
  Timer? _searchDebounce;
  DateTime? _requiredDate;
  String _sortBy = 'latest';
  String _reqTab = 'all';

  static const _typeOptions = ['Tractor', 'Harvester', 'Rotavator', 'Sprayer', 'Seed Drill', 'Thresher'];

  static final List<Map<String, dynamic>> _sampleMachines = [
    {
      'id': 'demo_eq_1',
      'name': 'Mahindra 575 DI Tractor',
      'type': 'Tractor',
      'capacity': '45 HP • With Operator',
      'district': 'Nashik',
      'location': 'Dindori, Nashik',
      'hourlyRate': 850,
      'perAcreRate': 1400,
      'ownerVerified': true,
    },
    {
      'id': 'demo_eq_2',
      'name': 'John Deere 5310 Harvester',
      'type': 'Harvester',
      'capacity': '50 HP • Combine',
      'district': 'Nashik',
      'location': 'Kalwan, Nashik',
      'hourlyRate': 2200,
      'perAcreRate': 3200,
      'ownerVerified': true,
    },
    {
      'id': 'demo_eq_3',
      'name': 'Shaktiman Rotavator 6ft',
      'type': 'Rotavator',
      'capacity': '6 ft • 48 blades',
      'district': 'Pune',
      'location': 'Junnar, Pune',
      'hourlyRate': 600,
      'perAcreRate': 950,
      'ownerVerified': false,
    },
    {
      'id': 'demo_eq_4',
      'name': 'Battery Sprayer 16L (Drone assist)',
      'type': 'Sprayer',
      'capacity': '16 L • 8 acres/day',
      'district': 'Nashik',
      'location': 'Ojhar, Nashik',
      'hourlyRate': 350,
      'perAcreRate': 420,
      'ownerVerified': true,
    },
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _districtCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), _load);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getEquipmentList(
        type: _typeFilter.isEmpty ? null : _typeFilter,
        query: _searchCtrl.text.trim(),
        district: _districtCtrl.text.trim(),
        operator: _operatorFilter.isEmpty ? null : _operatorFilter,
      ),
      ApiService.getMyEquipmentBookings(),
      ApiService.getMyEquipmentDemandPosts(),
    ]);
    if (!mounted) return;
    final machines = results[0];
    setState(() {
      _usingSample = machines.isEmpty;
      _machines = machines.isEmpty ? _sampleMachines : machines;
      _bookings = [..._localEquipmentBookings, ...results[1]];
      _demandPosts = results[2];
      _loading = false;
    });
  }

  /// Client-side date filter + sort — web `visibleMachines` parity.
  List<Map<String, dynamic>> get _visibleMachines {
    var rows = [..._machines];
    if (_requiredDate != null) {
      final iso = _requiredDate!.toIso8601String().substring(0, 10);
      rows = rows
          .where((m) =>
              strOf(m, ['nextAvailableDate']).isNotEmpty &&
              strOf(m, ['nextAvailableDate']).compareTo(iso) <= 0)
          .toList();
    }
    double rate(Map<String, dynamic> m) =>
        (numOf(m, ['ratePerDay', 'hourlyRate', 'perAcreRate']) ?? 0).toDouble();
    switch (_sortBy) {
      case 'rateAsc':
        rows.sort((a, b) => rate(a).compareTo(rate(b)));
        break;
      case 'rateDesc':
        rows.sort((a, b) => rate(b).compareTo(rate(a)));
        break;
      case 'available':
        rows.sort((a, b) => strOf(a, ['nextAvailableDate'], '9999').compareTo(strOf(b, ['nextAvailableDate'], '9999')));
        break;
    }
    return rows;
  }

  List<Map<String, dynamic>> get _filteredBookings {
    if (_reqTab == 'all') return _bookings;
    final wanted = _kReqStatusMap[_reqTab] ?? const [];
    return _bookings.where((b) {
      final s = strOf(b, ['status'], 'pending').toLowerCase().replaceAll(' ', '_');
      return wanted.any((w) => s.contains(w));
    }).toList();
  }

  void _showPostRequestDialog() {
    final typeCtrl = TextEditingController(text: 'Tractor');
    final acresCtrl = TextEditingController();
    final villageCtrl = TextEditingController();
    final budgetCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var dateFrom = DateTime.now().add(const Duration(days: 1));
    var dateTo = DateTime.now().add(const Duration(days: 3));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            trLang(widget.lang, 'Post Equipment Request', 'मशीन की ज़रूरत पोस्ट करें', 'यंत्र गरज पोस्ट करा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  trLang(
                    widget.lang,
                    'Owners near you will send quotes for your request.',
                    'आपके इलाके के मालिक आपके अनुरोध पर कोटेशन भेजेंगे।',
                    'तुमच्या परिसरातील मालक तुमच्या विनंतीवर कोटेशन पाठवतील.',
                  ),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                TextField(controller: typeCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Machine Type', 'मशीन प्रकार', 'यंत्र प्रकार'))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: dateFrom,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 90)),
                          );
                          if (d != null) setDlg(() => dateFrom = d);
                        },
                        child: InputDecorator(
                          decoration: farmerInputDeco(trLang(widget.lang, 'From', 'से', 'पासून')),
                          child: Text(dateFrom.toIso8601String().substring(0, 10), style: GoogleFonts.inter(fontSize: 12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: dateTo,
                            firstDate: dateFrom,
                            lastDate: DateTime.now().add(const Duration(days: 90)),
                          );
                          if (d != null) setDlg(() => dateTo = d);
                        },
                        child: InputDecorator(
                          decoration: farmerInputDeco(trLang(widget.lang, 'To', 'तक', 'पर्यंत')),
                          child: Text(dateTo.toIso8601String().substring(0, 10), style: GoogleFonts.inter(fontSize: 12)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: acresCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Acres (optional)', 'एकड़ (वैकल्पिक)', 'एकर (ऐच्छिक)')),
                ),
                const SizedBox(height: 10),
                TextField(controller: villageCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Village / Location', 'गांव / स्थान', 'गाव / ठिकाण'))),
                const SizedBox(height: 10),
                TextField(
                  controller: budgetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Budget ₹/hour (optional)', 'बजट ₹/घंटा (वैकल्पिक)', 'बजेट ₹/तास (ऐच्छिक)')),
                ),
                const SizedBox(height: 10),
                TextField(controller: notesCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Notes', 'टिप्पणी', 'टीप'))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: () async {
                if (typeCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                try {
                  await ApiService.createEquipmentDemandPost(
                    machineType: typeCtrl.text.trim(),
                    dateFrom: dateFrom.toIso8601String().substring(0, 10),
                    dateTo: dateTo.toIso8601String().substring(0, 10),
                    acres: double.tryParse(acresCtrl.text),
                    village: villageCtrl.text.trim(),
                    budgetPerHourRupees: double.tryParse(budgetCtrl.text),
                    notes: notesCtrl.text.trim(),
                  );
                } on ApiException catch (e) {
                  if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                  return;
                }
                await _load();
                if (mounted) {
                  farmerToast(
                    context,
                    trLang(widget.lang, 'Request posted! Owners will quote.', 'अनुरोध पोस्ट हुआ! मालिक कोटेशन भेजेंगे।', 'विनंती पोस्ट झाली! मालक कोटेशन पाठवतील.'),
                    _accent,
                  );
                }
              },
              child: Text(trLang(widget.lang, 'Post Request', 'अनुरोध पोस्ट करें', 'विनंती पोस्ट करा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMachineDetail(Map<String, dynamic> machine) async {
    final id = strOf(machine, ['id', '_id']);
    final isDemo = id.startsWith('demo_');
    final slots = isDemo ? <Map<String, dynamic>>[] : await ApiService.getEquipmentSlots(id);
    if (!mounted) return;

    final nameCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final hoursCtrl = TextEditingController(text: '2');
    Map<String, dynamic>? quote;
    String? selectedSlotId;
    var booking = false;

    final user = await StorageService.getUser();
    nameCtrl.text = user?.name ?? '';
    locationCtrl.text = [user?.village, user?.district].where((e) => (e ?? '').isNotEmpty).join(', ');
    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.agriculture_rounded, color: _accent, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strOf(machine, ['name', 'title'], 'Farm Machinery'),
                            style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                          ),
                          Text(
                            '${strOf(machine, ['type'], 'Machine')} • ${strOf(machine, ['location', 'district'], 'Maharashtra')}',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, size: 20)),
                  ],
                ),
                const Divider(height: 20),

                // Slots
                Text(
                  trLang(widget.lang, 'Available Slots', 'उपलब्ध स्लॉट', 'उपलब्ध स्लॉट'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                if (slots.isEmpty)
                  Text(
                    trLang(
                      widget.lang,
                      'No open slots published — owner confirms timing on booking.',
                      'कोई स्लॉट उपलब्ध नहीं — बुकिंग पर मालिक समय तय करेगा।',
                      'स्लॉट उपलब्ध नाहीत — बुकिंगवर मालक वेळ ठरवेल.',
                    ),
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: slots.map((slot) {
                      final slotId = strOf(slot, ['id', '_id']);
                      final label = '${strOf(slot, ['date'], '')} ${strOf(slot, ['startTime', 'start'], '')}'.trim();
                      final full = (strOf(slot, ['status'], 'open')).toLowerCase() != 'open';
                      final selected = selectedSlotId == slotId;
                      return GestureDetector(
                        onTap: full
                            ? null
                            : () => setSheet(() => selectedSlotId = selected ? null : slotId),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: selected ? _accent : (full ? const Color(0xFFF1F5F9) : Colors.white),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: selected ? _accent : const Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            full ? '$label • Full' : label,
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: selected ? Colors.white : (full ? const Color(0xFF94A3B8) : const Color(0xFF334155)),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 14),

                TextField(controller: nameCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Your Name', 'आपका नाम', 'तुमचे नाव'))),
                const SizedBox(height: 10),
                TextField(controller: locationCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Work Location (Farm)', 'काम की जगह (खेत)', 'कामाची जागा (शेत)'))),
                const SizedBox(height: 10),
                TextField(
                  controller: hoursCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Hours Needed', 'कितने घंटे', 'किती तास')),
                ),
                const SizedBox(height: 12),

                if (quote != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F3FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFDDD6FE)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          trLang(widget.lang, 'Estimated Quote', 'अनुमानित राशि', 'अंदाजे रक्कम'),
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF5B21B6)),
                        ),
                        Text(
                          _quoteText(quote!),
                          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF5B21B6)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: booking
                            ? null
                            : () async {
                                final hours = double.tryParse(hoursCtrl.text) ?? 2;
                                if (isDemo) {
                                  setSheet(() => quote = {
                                        'totalRupees': (hours * (_num(machine, ['hourlyRate']) ?? 800)).round(),
                                        'demo': true,
                                      });
                                  return;
                                }
                                try {
                                  final q = await ApiService.getEquipmentQuote(id, hours: hours);
                                  setSheet(() => quote = q);
                                } on ApiException catch (e) {
                                  if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                                }
                              },
                        icon: const Icon(Icons.request_quote_rounded, size: 16),
                        label: Text(trLang(widget.lang, 'Get Quote', 'कोटेशन पाएं', 'कोटेशन मिळवा')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _accent,
                          side: const BorderSide(color: _accent),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: booking
                            ? null
                            : () async {
                                setSheet(() => booking = true);
                                final map = <String, dynamic>{
                                  'id': 'eqb_${DateTime.now().millisecondsSinceEpoch}',
                                  'equipmentName': strOf(machine, ['name', 'title'], 'Farm Machinery'),
                                  'type': strOf(machine, ['type'], 'Machine'),
                                  'workLocation': locationCtrl.text,
                                  'hours': hoursCtrl.text,
                                  'status': 'Requested',
                                  'date': DateTime.now().toString().substring(0, 10),
                                };
                                if (!isDemo) {
                                  try {
                                    if (selectedSlotId != null) {
                                      final res = await ApiService.bookEquipmentSlot(
                                        selectedSlotId!,
                                        farmerName: nameCtrl.text,
                                        workLocation: locationCtrl.text,
                                      );
                                      map['id'] = strOf(res, ['id', '_id'], map['id'] as String);
                                    } else {
                                      await ApiService.joinEquipmentWaitlist(id);
                                      map['status'] = 'Waitlisted';
                                    }
                                  } on ApiException catch (e) {
                                    setSheet(() => booking = false);
                                    if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                                    return;
                                  }
                                }
                                _localEquipmentBookings.insert(0, map);
                                await _load();
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  farmerToast(
                                    context,
                                    trLang(widget.lang, 'Booking request sent to owner!', 'बुकिंग अनुरोध मालिक को भेजा गया!', 'बुकिंग विनंती मालकाकडे पाठवली!'),
                                    _accent,
                                  );
                                }
                              },
                        icon: booking
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check_circle_rounded, size: 16),
                        label: Text(trLang(widget.lang, 'Book Now', 'बुक करें', 'बुक करा')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _quoteText(Map<String, dynamic> quote) {
    final rupees = quote['totalRupees'] ?? quote['total'];
    if (rupees != null) return '₹$rupees';
    final paisa = quote['totalPaisa'] ?? quote['amountPaisa'];
    if (paisa is num) return '₹${(paisa / 100).round()}';
    return '₹—';
  }

  num? _num(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is num) return v;
      if (v != null) return num.tryParse(v.toString());
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Rent Machinery (यंत्र किराए)', 'कृषि यंत्र किराए पर', 'कृषी यंत्रे भाड्याने'),
      subtitle: trLang(
        widget.lang,
        'Tractors, harvesters & sprayers near you — book by hour or acre',
        'ट्रैक्टर, हार्वेस्टर, स्प्रेयर — घंटे या एकड़ के हिसाब से बुक करें',
        'ट्रॅक्टर, हार्वेस्टर, स्प्रेयर — तास किंवा एकर प्रमाणे बुक करा',
      ),
      icon: Icons.agriculture_rounded,
      iconColor: _accent,
      scrollable: false,
      child: Column(
        children: [
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'Find Equipment', 'उपकरण खोजें', 'यंत्र शोधा'),
              '${trLang(widget.lang, 'My Requests', 'मेरे अनुरोध', 'माझ्या विनंत्या')} (${_bookings.length})',
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : _tab == 0
                    ? _buildBrowse()
                    : _buildBookings(),
          ),
        ],
      ),
    );
  }

  Widget _buildBrowse() {
    final machines = _visibleMachines;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        // Request Equipment (web top button -> demand-post form)
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _showPostRequestDialog,
            icon: const Icon(Icons.campaign_rounded, size: 16),
            label: Text(trLang(widget.lang, 'Request Equipment', 'उपकरण का अनुरोध करें', 'यंत्र विनंती करा')),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Toolbar (web EquipmentRentalView parity)
        TextField(
          controller: _searchCtrl,
          onChanged: _onSearchChanged,
          decoration: farmerInputDeco('Search machine or type…', icon: Icons.search_rounded),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _typeFilter,
                isDense: true,
                isExpanded: true,
                decoration: farmerInputDeco(trLang(widget.lang, 'Type', 'प्रकार', 'प्रकार')),
                items: [
                  const DropdownMenuItem(value: '', child: Text('All types', style: TextStyle(fontSize: 11))),
                  ..._typeOptions.map((t) => DropdownMenuItem(
                        value: t,
                        child: Text(t, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
                      )),
                ],
                onChanged: (v) {
                  setState(() => _typeFilter = v ?? '');
                  _load();
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _operatorFilter,
                isDense: true,
                isExpanded: true,
                decoration: farmerInputDeco(trLang(widget.lang, 'Operator', 'ऑपरेटर', 'ऑपरेटर')),
                items: const [
                  DropdownMenuItem(value: '', child: Text('Any operator option', style: TextStyle(fontSize: 10.5), overflow: TextOverflow.ellipsis)),
                  DropdownMenuItem(value: 'withOperator', child: Text('With operator', style: TextStyle(fontSize: 10.5), overflow: TextOverflow.ellipsis)),
                  DropdownMenuItem(value: 'withoutOperator', child: Text('Without operator', style: TextStyle(fontSize: 10.5), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) {
                  setState(() => _operatorFilter = v ?? '');
                  _load();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _districtCtrl,
                onSubmitted: (_) => _load(),
                onChanged: _onSearchChanged,
                decoration: farmerInputDeco('District / area', icon: Icons.location_on_outlined),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: InkWell(
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _requiredDate ?? now,
                    firstDate: now.subtract(const Duration(days: 1)),
                    lastDate: now.add(const Duration(days: 365)),
                  );
                  if (picked != null) setState(() => _requiredDate = picked);
                },
                borderRadius: BorderRadius.circular(10),
                child: InputDecorator(
                  decoration: farmerInputDeco(trLang(widget.lang, 'Needed by', 'कब चाहिए', 'केव्हा हवे')),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _requiredDate == null
                              ? 'mm/dd/yyyy'
                              : '${_requiredDate!.month.toString().padLeft(2, '0')}/${_requiredDate!.day.toString().padLeft(2, '0')}/${_requiredDate!.year}',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: _requiredDate == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      if (_requiredDate != null)
                        GestureDetector(
                          onTap: () => setState(() => _requiredDate = null),
                          child: const Icon(Icons.close_rounded, size: 13, color: Color(0xFF94A3B8)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _sortBy,
                isDense: true,
                isExpanded: true,
                decoration: farmerInputDeco(trLang(widget.lang, 'Sort by', 'क्रम', 'क्रम')),
                items: _kSorts
                    .map((s) => DropdownMenuItem(
                          value: s.$1,
                          child: Text(s.$2, style: const TextStyle(fontSize: 10.5), overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _sortBy = v ?? 'latest'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (_usingSample) farmerSampleBanner(widget.lang),
        if (machines.isEmpty)
          farmerEmptyState(
            Icons.agriculture_rounded,
            trLang(widget.lang, 'No equipment matches these filters', 'कोई उपकरण इन फ़िल्टर से मेल नहीं खाता', 'या फिल्टरशी जुळणारे यंत्र नाही'),
            trLang(
              widget.lang,
              'Try widening the area or date.',
              'क्षेत्र या तारीख बढ़ाकर देखें।',
              'क्षेत्र किंवा तारीख वाढवून पहा.',
            ),
            _accent,
          )
        else
          ...machines.map(_buildMachineCard),
      ],
    );
  }

  /// Machine card — web EquipmentRentalView parity (type chip, Verified Owner,
  /// "location · by owner", rate/acre-hr, Operator row, Next Available,
  /// View Details + Request Equipment).
  Widget _buildMachineCard(Map<String, dynamic> m) {
    final verified = m['ownerVerified'] == true || m['verified'] == true;
    final rate = numOf(m, ['ratePerDay', 'hourlyRate', 'perAcreRate']);
    final unit = strOf(m, ['pricingUnit']).toLowerCase();
    final perAcre = unit.contains('acre') ||
        (unit.isEmpty && m['perAcreRate'] != null && m['ratePerDay'] == null && m['hourlyRate'] == null);
    final rateText = rate == null ? '—' : '₹${rate.round()}${perAcre ? '/acre' : '/hr'}';
    final operatorLabel = _kOperatorLabels[strOf(m, ['operatorOption'], 'withoutOperator')] ?? 'Without operator';
    final nextAvailable = strOf(m, ['nextAvailableDate']);
    final location = strOf(m, ['location', 'district'], '—');
    final owner = strOf(m, ['ownerName', 'owner'], 'Owner');

    return farmerCard(
      borderColor: const Color(0xFFDDD6FE),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(strOf(m, ['type'], 'Machine'), _accent),
              const SizedBox(width: 8),
              if (verified)
                farmerStatusChip(
                  trLang(widget.lang, 'Verified Owner', 'सत्यापित मालिक', 'सत्यापित मालक'),
                  const Color(0xFF15803D),
                ),
              const Spacer(),
              Text(
                rateText,
                style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w900, color: _accent),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            strOf(m, ['name', 'title'], 'Farm Machinery'),
            style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
          const SizedBox(height: 2),
          Text(
            '$location · ${trLang(widget.lang, 'by', 'द्वारा', 'कडून')} $owner',
            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
          ),
          const Divider(height: 16, color: Color(0xFFF1F5F9)),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'OPERATOR', 'ऑपरेटर', 'ऑपरेटर'),
                      style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 0.4),
                    ),
                    Text(
                      operatorLabel,
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'NEXT AVAILABLE', 'अगली उपलब्धता', 'पुढील उपलब्धता'),
                      style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 0.4),
                    ),
                    Text(
                      nextAvailable.isEmpty
                          ? trLang(widget.lang, 'Ask owner', 'मालिक से पूछें', 'मालकाला विचारा')
                          : nextAvailable,
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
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
                child: OutlinedButton(
                  onPressed: () => _openMachineDetail(m),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(trLang(widget.lang, 'View Details', 'विवरण देखें', 'तपशील पहा')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _openMachineDetail(m),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  child: Text(trLang(widget.lang, 'Request Equipment', 'उपकरण का अनुरोध करें', 'यंत्र विनंती करा')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBookings() {
    final hasAny = _bookings.isNotEmpty || _demandPosts.isNotEmpty;
    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // Post Equipment Request — web parity (/farmer/equipment "Post Equipment Request")
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _showPostRequestDialog,
              icon: const Icon(Icons.campaign_rounded, size: 16),
              label: Text(trLang(widget.lang, 'Post Equipment Request', 'मशीन अनुरोध पोस्ट करें', 'यंत्र विनंती पोस्ट करा')),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Status chips — web verbatim (All / Pending / Accepted / Upcoming /
          // Completed / Declined / Cancelled)
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _kReqTabs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final t = _kReqTabs[i];
                final active = _reqTab == t.$1;
                return GestureDetector(
                  onTap: () => setState(() => _reqTab = t.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: active ? _accent : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: active ? _accent : const Color(0xFFCBD5E1)),
                    ),
                    child: Text(
                      t.$2,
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
          const SizedBox(height: 12),
          if (!hasAny)
            farmerEmptyState(
              Icons.event_note_rounded,
              trLang(
                widget.lang,
                'No requests yet — find equipment and send one.',
                'अभी कोई अनुरोध नहीं — उपकरण खोजें और भेजें।',
                'अजून विनंती नाही — यंत्र शोधा आणि पाठवा.',
              ),
              '',
              _accent,
            ),
          if (_demandPosts.isNotEmpty) ...[
            Text(
              trLang(widget.lang, 'My Equipment Requests', 'मेरे मशीन अनुरोध', 'माझ्या यंत्र विनंत्या'),
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 8),
            ..._demandPosts.map((p) {
              final id = strOf(p, ['id', '_id']);
              return farmerCard(
                borderColor: const Color(0xFFDDD6FE),
                child: Row(
                  children: [
                    const Icon(Icons.campaign_rounded, color: _accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strOf(p, ['machineType', 'type'], 'Equipment'),
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                          ),
                          Text(
                            '${strOf(p, ['dateFrom'], '')} → ${strOf(p, ['dateTo'], '')}'
                            '${p['acres'] != null ? ' • ${p['acres']} acres' : ''}'
                            '${p['budgetPerHourRupees'] != null ? ' • ₹${p['budgetPerHourRupees']}/hr' : ''}',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                          if (numOf(p, ['quotesCount', 'quoteCount']) != null)
                            Text(
                              '${p['quotesCount'] ?? p['quoteCount']} ${trLang(widget.lang, 'quotes received', 'कोटेशन मिले', 'कोटेशन आले')}',
                              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
                            ),
                        ],
                      ),
                    ),
                    farmerStatusChip(strOf(p, ['status'], 'open').toUpperCase(), const Color(0xFF15803D)),
                    if (id.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFB91C1C)),
                        onPressed: () async {
                          final ok = await ApiService.deleteEquipmentDemandPost(id);
                          if (mounted) {
                            farmerToast(
                              context,
                              ok
                                  ? trLang(widget.lang, 'Request withdrawn', 'अनुरोध वापस लिया गया', 'विनंती मागे घेतली')
                                  : trLang(widget.lang, 'Could not withdraw', 'वापस नहीं ले सके', 'मागे घेऊ शकलो नाही'),
                              ok ? const Color(0xFFB91C1C) : Colors.red.shade700,
                            );
                            if (ok) _load();
                          }
                        },
                      ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 4),
          ],
          if (_bookings.isNotEmpty && _filteredBookings.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  trLang(
                    widget.lang,
                    'No ${_kReqTabs.firstWhere((t) => t.$1 == _reqTab).$2.toLowerCase()} requests right now.',
                    'अभी कोई ऐसा अनुरोध नहीं।',
                    'सध्या अशी विनंती नाही.',
                  ),
                  style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                ),
              ),
            ),
          if (_filteredBookings.isNotEmpty) ...[
            Text(
              trLang(widget.lang, 'My Bookings', 'मेरी बुकिंग', 'माझ्या बुकिंग'),
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 8),
          ],
          ..._filteredBookings.map((b) {
          final status = strOf(b, ['status'], 'Requested');
          final cancelled = status.toLowerCase().contains('cancel');
          final id = strOf(b, ['id', '_id']);
          return farmerCard(
            borderColor: const Color(0xFFDDD6FE),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strOf(b, ['equipmentName', 'name', 'equipment'], 'Machinery Booking'),
                        style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                      ),
                    ),
                    farmerStatusChip(
                      status,
                      cancelled
                          ? const Color(0xFFB91C1C)
                          : status.toLowerCase().contains('confirm')
                              ? const Color(0xFF15803D)
                              : const Color(0xFFB45309),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${strOf(b, ['type'], '')} • ${trLang(widget.lang, 'Hours', 'घंटे', 'तास')}: ${strOf(b, ['hours'], '—')}',
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                if (strOf(b, ['workLocation']).isNotEmpty)
                  Text(
                    strOf(b, ['workLocation']),
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                  ),
                if (!cancelled && id.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final ok = id.startsWith('eqb_') || await ApiService.cancelEquipmentBooking(id);
                        if (ok) {
                          setState(() => b['status'] = 'Cancelled');
                          _localEquipmentBookings.removeWhere((e) => e['id'] == id);
                          if (mounted) {
                            farmerToast(context, trLang(widget.lang, 'Booking cancelled', 'बुकिंग रद्द हुई', 'बुकिंग रद्द झाली'), const Color(0xFFB91C1C));
                          }
                        }
                      },
                      icon: const Icon(Icons.cancel_outlined, size: 15),
                      label: Text(trLang(widget.lang, 'Cancel Booking', 'बुकिंग रद्द करें', 'बुकिंग रद्द करा')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB91C1C),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                        textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
        ],
      ),
    );
  }
}
