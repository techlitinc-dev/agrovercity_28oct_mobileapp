// ==========================================================================
// FARMER PAGE (docs/02) — dedicated page (converted from modal sheet)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import 'farmer_page_common.dart';

final List<Map<String, dynamic>> _localEquipmentBookings = [];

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
  String _typeFilter = 'All';
  final TextEditingController _searchCtrl = TextEditingController();

  static const _typeFilters = ['All', 'Tractor', 'Harvester', 'Rotavator', 'Sprayer', 'Seed Drill', 'Thresher'];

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

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getEquipmentList(
        type: _typeFilter == 'All' ? null : _typeFilter,
        query: _searchCtrl.text.trim(),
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
              trLang(widget.lang, 'Browse Machines', 'मशीनें देखें', 'यंत्रे पहा'),
              trLang(widget.lang, 'My Requests', 'मेरे अनुरोध', 'माझ्या विनंत्या'),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        TextField(
          controller: _searchCtrl,
          onSubmitted: (_) => _load(),
          decoration: farmerInputDeco(
            trLang(widget.lang, 'Search machinery...', 'मशीन खोजें...', 'यंत्र शोधा...'),
            icon: Icons.search_rounded,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _typeFilters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final f = _typeFilters[i];
              final active = f == _typeFilter;
              return GestureDetector(
                onTap: () {
                  setState(() => _typeFilter = f);
                  _load();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: active ? _accent : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: active ? _accent : const Color(0xFFCBD5E1)),
                  ),
                  child: Text(
                    f,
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
        if (_usingSample) farmerSampleBanner(widget.lang),
        if (_machines.isEmpty)
          farmerEmptyState(
            Icons.agriculture_rounded,
            trLang(widget.lang, 'No machinery found', 'कोई मशीन नहीं मिली', 'यंत्र सापडली नाहीत'),
            trLang(widget.lang, 'Try a different filter or search.', 'दूसरा फ़िल्टर आज़माएं।', 'दुसरे फिल्टर वापरून पहा.'),
            _accent,
          )
        else
          ..._machines.map((m) {
            final verified = m['ownerVerified'] == true || m['verified'] == true;
            final hourly = _num(m, ['hourlyRate', 'ratePerHour']);
            final perAcre = _num(m, ['perAcreRate', 'ratePerAcre']);
            return farmerCard(
              borderColor: const Color(0xFFDDD6FE),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F3FF),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(Icons.agriculture_rounded, color: _accent, size: 22),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strOf(m, ['name', 'title'], 'Farm Machinery'),
                              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                            ),
                            Text(
                              '${strOf(m, ['type'], 'Machine')} • ${strOf(m, ['capacity', 'operatorOption'], '')}',
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      if (verified)
                        farmerStatusChip(
                          trLang(widget.lang, 'Verified', 'सत्यापित', 'सत्यापित'),
                          const Color(0xFF15803D),
                        ),
                    ],
                  ),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF64748B)),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          strOf(m, ['location', 'district'], 'Maharashtra'),
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                        ),
                      ),
                      if (hourly != null)
                        Text(
                          '₹$hourly/hr',
                          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: _accent),
                        ),
                      if (perAcre != null)
                        Text(
                          '  •  ₹$perAcre/acre',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openMachineDetail(m),
                      icon: const Icon(Icons.calendar_month_rounded, size: 15),
                      label: Text(trLang(widget.lang, 'View Slots & Book', 'स्लॉट देखें व बुक करें', 'स्लॉट पहा व बुक करा')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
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
          if (!hasAny)
            farmerEmptyState(
              Icons.event_note_rounded,
              trLang(widget.lang, 'No requests yet', 'अभी कोई अनुरोध नहीं', 'अजून विनंती नाही'),
              trLang(
                widget.lang,
                'Book a machine from Find Equipment, or post a request so owners quote you.',
                'मशीन बुक करें, या अनुरोध पोस्ट करें ताकि मालिक कोटेशन भेजें।',
                'यंत्र बुक करा, किंवा विनंती पोस्ट करा म्हणजे मालक कोटेशन पाठवतील.',
              ),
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
          if (_bookings.isNotEmpty) ...[
            Text(
              trLang(widget.lang, 'My Bookings', 'मेरी बुकिंग', 'माझ्या बुकिंग'),
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 8),
          ],
          ..._bookings.map((b) {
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
