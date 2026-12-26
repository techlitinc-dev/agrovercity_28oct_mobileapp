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
import '../../utils/land_units.dart';
import '../chat/chat_thread_page.dart';
import '../equipment/equipment_chat_lock_sheet.dart';
import 'farmer_page_common.dart';

final List<Map<String, dynamic>> _localEquipmentBookings = [];

/// Web OPERATOR_LABEL verbatim (EquipmentRentalView.tsx).
const _kOperatorLabels = {
  'withOperator': 'With operator',
  'withoutOperator': 'Without operator',
  'both': 'Operator optional',
};

/// Request-status filter tabs (Counter Requests tab removed 2026-12-23 per
/// user decision — countered offers now surface under Pending / All with
/// their Accept/Decline Counter actions on the card).
const _kReqTabs = [
  ('all', 'All'),
  ('pending', 'Pending'),
  ('upcoming', 'Accepted / Upcoming'),
  ('completed', 'Completed'),
  ('closed', 'Declined / Cancelled'),
];

/// Normalized booking statuses per tab — includes server `accepted` /
/// `approved` / `work_started` so accepted jobs never vanish from Upcoming,
/// and the countered statuses so owner counter offers stay visible under
/// Pending after the dedicated Counter tab was removed.
const _kReqStatusMap = {
  'pending': {'pending', 'requested', 'countered', 'counter_offered'},
  'upcoming': {
    'booked', 'accepted', 'approved', 'confirmed',
    'in_progress', 'work_started', 'scheduled', 'not_started',
  },
  'completed': {'completed', 'done'},
  'closed': {'rejected', 'cancelled', 'declined', 'expired', 'withdrawn'},
};

/// Counter-offer statuses (card chip + Accept/Decline Counter actions) — a
/// card-level concept since the Counter filter tab was removed 2026-12-23.
const _kCounteredStatuses = {'countered', 'counter_offered'};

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
  List<Map<String, dynamic>> _damageClaims = [];
  String _typeFilter = '';
  String _operatorFilter = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _districtCtrl = TextEditingController();
  Timer? _searchDebounce;
  DateTime? _requiredDate;
  String _sortBy = 'latest';
  String _reqTab = 'all';
  String? _bookingBusyId;

  // 2026-12-26: derived from the LIVE feed (distinct server `type` values,
  // sorted) instead of a hardcoded Title-case list — the server matches
  // `type` exactly (case-insensitively since the 12-26 backend patch), and
  // owner/seed types are lowercase ("tractor"), so a hardcoded "Tractor"
  // option silently filtered everything out.
  List<String> get _typeOptions {
    final types = <String>{};
    for (final m in _machines) {
      final t = strOf(m, ['type']).trim();
      if (t.isNotEmpty) types.add(t);
    }
    return types.toList()..sort();
  }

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
      ApiService.getMyDamageClaims(),
    ]);
    if (!mounted) return;
    final machines = results[0];
    setState(() {
      // No sample board (2026-12-17) — an empty live board renders the
      // honest empty state below instead of fabricated demo machines.
      _machines = machines;
      _bookings = [..._localEquipmentBookings, ...results[1]];
      _demandPosts = results[2];
      _damageClaims = results[3];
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
    final wanted = _kReqStatusMap[_reqTab] ?? const <String>{};
    return _bookings.where((b) {
      final s = strOf(b, ['status'], 'pending').toLowerCase().replaceAll(' ', '_');
      return wanted.contains(s);
    }).toList();
  }

  List<Map<String, dynamic>> get _filteredDemandPosts {
    if (_reqTab == 'all') return _demandPosts;
    if (_reqTab == 'pending') {
      return _demandPosts
          .where((p) => strOf(p, ['status'], 'open').toLowerCase() == 'open')
          .toList();
    }
    if (_reqTab == 'closed') {
      return _demandPosts
          .where((p) => strOf(p, ['status'], 'open').toLowerCase() != 'open')
          .toList();
    }
    return const [];
  }

  void _showPostRequestDialog() {
    // Empty by default (2026-12-17) — no demo machine type gets submitted.
    final typeCtrl = TextEditingController();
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
                TextField(
                  controller: typeCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Machine Type', 'मशीन प्रकार', 'यंत्र प्रकार'),
                    hint: trLang(widget.lang, 'e.g. Tractor, Rotavator', 'जैसे ट्रैक्टर, रोटावेटर', 'उदा. ट्रॅक्टर, रोटाव्हेटर'),
                  ),
                ),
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

  /// Owner quotes on one of my requests — the server embeds the quotes in
  /// the /mine post row (live-verified 2026-12-17: {ownerName, rateRupees,
  /// message, availableFrom/To, status}); the standalone
  /// /v1/equipment/demand-posts/{id}/quotes route 405s, so this sheet reads
  /// the embedded list. Fields absent from the payload render as "—".
  void _showQuotesSheet(Map<String, dynamic> post) {
    final raw = post['quotes'];
    final quotes = raw is List
        ? raw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : <Map<String, dynamic>>[];
    final machine = strOf(post, ['machineType', 'type'], 'Equipment');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1FAE5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.request_quote_rounded, color: Color(0xFF047857), size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trLang(widget.lang, 'Owner Quotes', 'मालिक के कोटेशन', 'मालकांचे कोटेशन'),
                          style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                        ),
                        Text(
                          '$machine · ${quotes.length} ${trLang(widget.lang, 'quotes', 'कोटेशन', 'कोटेशन')}',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (quotes.isEmpty)
                farmerEmptyState(
                  Icons.request_quote_rounded,
                  trLang(widget.lang, 'No quotes yet', 'अभी कोई कोटेशन नहीं', 'अजून कोटेशन नाही'),
                  trLang(
                    widget.lang,
                    'Owners near you will quote your request soon.',
                    'आपके आस-पास के मालिक जल्द ही कोटेशन भेजेंगे।',
                    'तुमच्या जवळचे मालक लवकरच कोटेशन पाठवतील.',
                  ),
                  const Color(0xFF047857),
                )
              else
                ...quotes.map((q) {
                  final rate = q['rateRupees'];
                  final owner = strOf(q, ['ownerName', 'owner', 'ownerId'], '—');
                  final msg = strOf(q, ['message']);
                  final from = strOf(q, ['availableFrom']);
                  final to = strOf(q, ['availableTo']);
                  final status = strOf(q, ['status'], 'open');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                owner,
                                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            farmerStatusChip(status.toUpperCase(), const Color(0xFF047857)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            if (rate is num)
                              Text(
                                '₹${rate.round()}/${trLang(widget.lang, 'hr', 'घं.', 'तास')}',
                                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w900, color: const Color(0xFF047857)),
                              ),
                            if (rate is num && (from.isNotEmpty || to.isNotEmpty)) ...[
                              const SizedBox(width: 8),
                              Text('·', style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF94A3B8))),
                              const SizedBox(width: 8),
                            ],
                            if (from.isNotEmpty || to.isNotEmpty)
                              Expanded(
                                child: Text(
                                  '${from.isNotEmpty ? from : '—'} → ${to.isNotEmpty ? to : '—'}',
                                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                        if (msg.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            msg,
                            style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF334155)),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 4),
              Text(
                trLang(
                  widget.lang,
                  'Contact the owner directly to accept a quote — phone numbers are shared once you connect.',
                  'कोटेशन स्वीकारने के लिए मालिक से सीधे संपर्क करें — जुड़ने पर फोन नंबर साझा होते हैं।',
                  'कोटेशन स्वीकारण्यासाठी मालकाशी थेट संपर्क करा — जोडल्यावर फोन नंबर शेअर होतात.',
                ),
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Web booking form parity — the website `Request <machine>` sheet
  /// (live-verified 2026-12-17 against /v1/equipment/{id}/slots?date=):
  /// indicative-rate note, Required Date picker driving the server's
  /// time-window slots (slotName + ₹priceRupees + availability), Work Type,
  /// Work Quantity + Unit, Farm Location, Notes and the verbatim disclaimer
  /// terms → POST /v1/equipment/slots/{slotId}/book (the server persists
  /// workQuantity/workUnit on the booking). The old hours/Get-Quote flow and
  /// the waitlist fallback were removed — the waitlist was a write-only
  /// black hole (no read endpoint; 404 when fed a machine id), which is why
  /// "pending" requests vanished and owners never saw them.
  Future<void> _openMachineDetail(Map<String, dynamic> machine) async {
    final id = strOf(machine, ['id', '_id']);
    final machineName = strOf(machine, ['name', 'title'], 'Equipment');

    var requiredDate = DateTime.now();
    var slots = <Map<String, dynamic>>[];
    var slotsLoading = true;
    String? slotsError;
    String? selectedSlotId;

    final nameCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final workTypeCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String unit = 'acres';
    var terms = false;
    var sending = false;

    final user = await StorageService.getUser();
    nameCtrl.text = user?.name ?? '';
    locationCtrl.text = [user?.village, user?.district].where((e) => (e ?? '').isNotEmpty).join(', ');
    if (!mounted) return;

    Future<void> loadSlots(StateSetter setSheet) async {
      setSheet(() {
        slotsLoading = true;
        slotsError = null;
        selectedSlotId = null;
      });
      try {
        final rows = await ApiService.getEquipmentSlots(
          id,
          date: requiredDate.toIso8601String().substring(0, 10),
        );
        if (!mounted) return;
        setSheet(() {
          slots = rows;
          slotsLoading = false;
        });
      } catch (e) {
        if (!mounted) return;
        setSheet(() {
          slotsLoading = false;
          slotsError = e is ApiException ? e.message : 'Could not load time windows — please try again.';
        });
      }
    }

    try {
      slots = await ApiService.getEquipmentSlots(
        id,
        date: requiredDate.toIso8601String().substring(0, 10),
      );
      slotsLoading = false;
    } catch (_) {
      slotsLoading = false;
      slotsError = 'Could not load time windows — please try again.';
    }
    if (!mounted) return;

    Future<void> pickDate(StateSetter setSheet) async {
      final d = await showDatePicker(
        context: context,
        initialDate: requiredDate,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 30)),
      );
      if (d != null) {
        requiredDate = d;
        await loadSlots(setSheet);
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
          final valid = selectedSlotId != null &&
              workTypeCtrl.text.trim().isNotEmpty &&
              qty > 0 &&
              locationCtrl.text.trim().isNotEmpty &&
              terms;
          return Container(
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
                            '${trLang(widget.lang, 'Request', 'अनुरोध', 'विनंती')} $machineName',
                            style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                          ),
                          Text(
                            '${strOf(machine, ['type'], 'Machine')} • ${strOf(machine, ['location', 'district'], '—')}',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, size: 20)),
                  ],
                ),
                const Divider(height: 20),

                // Website verbatim — indicative rate disclaimer.
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFFB45309)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          trLang(
                            widget.lang,
                            'The listed rate is indicative — fuel, travel, minimums and the actual quantity are agreed directly with the owner.',
                            'सूचीबद्ध दर सांकेतिक है — ईंधन, यात्रा, न्यूनतम और वास्तविक मात्रा की सहमति सीधे मालिक से होती है।',
                            'सूचीबद्ध दर सांकेतिक आहे — इंधन, प्रवास, किमान आणि वास्तविक प्रमाणाबाबत थेट मालकाशी समझती होते.',
                          ),
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Required Date — drives the server slot windows.
                InkWell(
                  onTap: () => pickDate(setSheet),
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: farmerInputDeco(
                      trLang(widget.lang, 'Required Date *', 'आवश्यक तारीख *', 'आवश्यक तारीख *'),
                      icon: Icons.calendar_month_rounded,
                    ),
                    child: Text(
                      '${requiredDate.day.toString().padLeft(2, '0')}/${requiredDate.month.toString().padLeft(2, '0')}/${requiredDate.year}',
                      style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF0F172A)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                Text(
                  trLang(widget.lang, 'Preferred Time Window *', 'पसंदीदा समय सीमा *', 'पसंदीदा वेळ खिडकी *'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                if (slotsLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator(color: _accent)),
                  )
                else if (slotsError != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(slotsError!, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF991B1B))),
                        TextButton(
                          onPressed: () => loadSlots(setSheet),
                          child: Text(trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न')),
                        ),
                      ],
                    ),
                  )
                else if (slots.isEmpty)
                  Text(
                    trLang(
                      widget.lang,
                      'No time windows for this date — try another date.',
                      'इस तारीख के लिए कोई समय सीमा नहीं — दूरी तारीख आज़माएं।',
                      'या तारखेसाठी वेळ खिडकी नाही — दुसरी तारीख वापरून पहा.',
                    ),
                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF94A3B8)),
                  )
                else
                  ...slots.map((slot) {
                    final slotId = strOf(slot, ['id', '_id']);
                    final name = strOf(slot, ['slotName'], '—');
                    final price = numOf(slot, ['priceRupees', 'price']);
                    final task = strOf(slot, ['recommendedTask']);
                    final status = strOf(slot, ['status'], 'available').toLowerCase();
                    final open = status == 'available' || status == 'open';
                    final selected = selectedSlotId == slotId;
                    return GestureDetector(
                      onTap: open
                          ? () => setSheet(() => selectedSlotId = selected ? null : slotId)
                          : null,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? _accent.withValues(alpha: 0.12)
                              : (open ? Colors.white : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: selected ? _accent : const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected ? Icons.check_circle_rounded : Icons.schedule_rounded,
                              size: 16,
                              color: selected ? _accent : (open ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: open ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                                    ),
                                  ),
                                  if (task.isNotEmpty)
                                    Text(
                                      task,
                                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                            if (price != null)
                              Text(
                                '₹${price.round()}',
                                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: open ? const Color(0xFF0F172A) : const Color(0xFF94A3B8)),
                              ),
                            const SizedBox(width: 8),
                            farmerStatusChip(
                              open
                                  ? trLang(widget.lang, 'Available', 'उपलब्ध', 'उपलब्ध')
                                  : trLang(widget.lang, 'Pending', 'लंबित', 'प्रलंबित'),
                              open ? const Color(0xFF15803D) : const Color(0xFFB45309),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 6),

                TextField(
                  controller: workTypeCtrl,
                  onChanged: (_) => setSheet(() {}),
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Work Type *', 'कार्य प्रकार *', 'कामाचा प्रकार *'),
                    hint: trLang(widget.lang, 'e.g. Ploughing, spraying', 'जैसे जुताई, छिड़काव', 'उदा. नांगरणी, फवारणी'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setSheet(() {}),
                        decoration: farmerInputDeco(
                          trLang(widget.lang, 'Work Quantity *', 'कार्य मात्रा *', 'कामाचे प्रमाण *'),
                          hint: trLang(widget.lang, 'e.g. 1', 'जैसे 1', 'उदा. 1'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: unit,
                        isDense: true,
                        isExpanded: true,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Unit *', 'इकाई *', 'एकक *')),
                        items: const [
                          DropdownMenuItem(value: 'acres', child: Text('Acres', style: TextStyle(fontSize: 11))),
                          DropdownMenuItem(value: 'guntha', child: Text('Guntha', style: TextStyle(fontSize: 11))),
                          DropdownMenuItem(value: 'bigha', child: Text('Bigha', style: TextStyle(fontSize: 11))),
                          DropdownMenuItem(value: 'hours', child: Text('Hours', style: TextStyle(fontSize: 11))),
                        ],
                        onChanged: (v) => setSheet(() => unit = v ?? 'acres'),
                      ),
                    ),
                  ],
                ),
                if (unit == 'guntha' || unit == 'bigha')
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      trLang(
                        widget.lang,
                        'Sent to the owner in acres (${qty > 0 ? ((unit == 'guntha' ? LandUnit.guntha : LandUnit.bigha).toAcres(qty)).toStringAsFixed(2) : '—'} acres).',
                        'मालिक को एकड़ में भेजा जाएगा (${qty > 0 ? ((unit == 'guntha' ? LandUnit.guntha : LandUnit.bigha).toAcres(qty)).toStringAsFixed(2) : '—'} एकड़)।',
                        'मालकाकडे एकरमध्ये पाठवले जाईल (${qty > 0 ? ((unit == 'guntha' ? LandUnit.guntha : LandUnit.bigha).toAcres(qty)).toStringAsFixed(2) : '—'} एकर).',
                      ),
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                    ),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  onChanged: (_) => setSheet(() {}),
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Farm Location *', 'खेत का स्थान *', 'शेताचे ठिकाण *'),
                    hint: trLang(widget.lang, 'Village, taluka', 'गांव, तालुका', 'गाव, तालुका'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Notes (optional)', 'टिप्पणी (वैकल्पिक)', 'टीप (ऐच्छिक)'),
                  ),
                ),
                const SizedBox(height: 12),

                // Website verbatim disclaimer terms.
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Checkbox(
                          value: terms,
                          onChanged: (v) => setSheet(() => terms = v ?? false),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setSheet(() => terms = !terms),
                          child: Text(
                            trLang(
                              widget.lang,
                              'Agrovercity only connects farmers and equipment owners. Final price, payment, equipment condition, operator arrangements, fuel, equipment transportation, work quality, safety, damage, cancellation, security deposits, and disputes are handled directly between the parties. Agrovercity does not hold payments or guarantee the equipment, operator, work quality, payment, safety, or completion. After acceptance, my contact details will be shared with the other party and their contact details will be shared with me.',
                              'Agrovercity केवल किसानों और उपकरण मालिकों को जोड़ता है। अंतिम मूल्य, भुगतान, उपकरण की स्थिति, ऑपरेटर व्यवस्था, ईंधन, उपकरण परिवहन, कार्य गुणवत्ता, सुरक्षा, नुकसान, रद्दीकरण, सुरक्षा जमा और विवाद सीधे पार्टियों के बीच तय होते हैं। Agrovercity भुगतान रोकता नहीं है और उपकरण, ऑपरेटर, कार्य गुणवत्ता, भुगतान, सुरक्षा या पूर्णता की गारंटी नहीं देता। स्वीकृति के बाद, मेरा संपर्क विवरण दूसरी पार्टी के साथ साझा किया जाएगा और उनका संपर्क विवरण मेरे साथ साझा किया जाएगा।',
                              'Agrovercity फक्त शेतकऱ्यांना व यंत्र मालकांना जोडते. अंतिम किंमत, पेमेंट, यंत्राची स्थिती, ऑपरेटर व्यवस्था, इंधन, यंत्र वाहतूक, कामाची गुणवत्ता, सुरक्षा, नुकसान, रद्दीकरण, सुरक्षा ठेव आणि वाद थेट पक्षांमध्ये तयार होतात. Agrovercity पेमेंट ठेवत नाही आणि यंत्र, ऑपरेटर, कामाची गुणवत्ता, पेमेंट, सुरक्षा किंवा पूर्णतेची हमी देत नाही. स्वीकृतीनंतर, माझी संपर्क माहिती दुसऱ्या पक्षासोबत शेअर होईल आणि त्यांची संपर्क माहिती माझ्यासोबत शेअर होईल.',
                            ),
                            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B), height: 1.4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                ElevatedButton.icon(
                  onPressed: (!valid || sending)
                      ? null
                      : () async {
                          setSheet(() => sending = true);
                          try {
                            // Server contract (BookSlotRequest): workUnit must
                            // be acres|hours|days — guntha/bigha are local
                            // land units, converted to their acre equivalent
                            // (the old verbatim send 422'd with
                            // VALIDATION_ERROR, so the request never reached
                            // the owner).
                            var sendUnit = unit;
                            var sendQty = qty;
                            if (unit == 'guntha' || unit == 'bigha') {
                              sendUnit = 'acres';
                              sendQty = (unit == 'guntha' ? LandUnit.guntha : LandUnit.bigha).toAcres(qty);
                            }
                            await ApiService.bookEquipmentSlot(
                              selectedSlotId!,
                              farmerName: nameCtrl.text.trim().isEmpty ? (user?.name ?? '') : nameCtrl.text.trim(),
                              workLocation: locationCtrl.text.trim(),
                              workType: workTypeCtrl.text.trim(),
                              notes: notesCtrl.text.trim(),
                              workQuantity: sendQty,
                              workUnit: sendUnit,
                            );
                          } on ApiException catch (e) {
                            setSheet(() => sending = false);
                            if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                            return;
                          } catch (_) {
                            setSheet(() => sending = false);
                            if (ctx.mounted) {
                              farmerToast(
                                ctx,
                                trLang(widget.lang, 'Could not send the request — please try again.', 'अनुरोध नहीं भेजा जा सका — कृपया पुनः प्रयास करें।', 'विनंती पाठवता आली नाही — कृपया पुन्हा प्रयत्न करा.'),
                                Colors.red.shade700,
                              );
                            }
                            return;
                          }
                          await _load();
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(
                                widget.lang,
                                'Request sent to the owner — track it under My Requests.',
                                'अनुरोध मालिक को भेजा गया — इसे मेरे अनुरोध में देखें।',
                                'विनंती मालकाकडे पाठवली — ती माझ्या विनंत्यांमध्ये पहा.',
                              ),
                              _accent,
                            );
                          }
                        },
                  icon: sending
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 16),
                  label: Text(
                    trLang(widget.lang, 'Send Request', 'अनुरोध भेजें', 'विनंती पाठवा'),
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ],
            ),
          ),
          );
        },
      ),
    );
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
              trLang(widget.lang, 'Chat', 'चैट', 'चॅट'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) {
              setState(() => _tab = i);
              if (i == 1) _load();
            },
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : _tab == 0
                    ? _buildBrowse()
                    : _tab == 1
                        ? _buildBookings()
                        : _buildChatTab(),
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
          // 2026-12-25: public owner reputation — the browse feed already
          // carries ratingAvg/ratingCount; show them so farmers can pick
          // trustworthy owners before booking.
          if (numOf(m, ['ratingAvg', 'averageRating']) != null &&
              (numOf(m, ['ratingCount', 'reviewsCount']) ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: [
                  const Icon(Icons.star_rounded, size: 13, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 3),
                  Text(
                    '${numOf(m, ['ratingAvg', 'averageRating'])!.toStringAsFixed(1)} (${numOf(m, ['ratingCount', 'reviewsCount'])})',
                    style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFFB45309)),
                  ),
                ],
              ),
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
                  key: ValueKey('reqFilter_${t.$1}'),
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
          // Damage claims window — always visible on every request tab
          // (equipment-owner claims filed against the farmer's bookings).
          _buildDamageClaims(),
          const SizedBox(height: 4),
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
            )
          else if (_filteredDemandPosts.isEmpty && _filteredBookings.isEmpty)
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
          if (_filteredDemandPosts.isNotEmpty) ...[
            Text(
              trLang(widget.lang, 'My Equipment Requests', 'मेरे मशीन अनुरोध', 'माझ्या यंत्र विनंत्या'),
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 8),
            ..._filteredDemandPosts.map((p) {
              final id = strOf(p, ['id', '_id']);
              final isOpen = strOf(p, ['status'], 'open').toLowerCase() == 'open';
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
                          if (p['quotes'] is List && (p['quotes'] as List).isNotEmpty)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () => _showQuotesSheet(p),
                                icon: const Icon(Icons.request_quote_rounded, size: 14, color: Color(0xFF047857)),
                                label: Text(
                                  trLang(
                                    widget.lang,
                                    'View quotes (${(p['quotes'] as List).length})',
                                    'कोटेशन देखें (${(p['quotes'] as List).length})',
                                    'कोटेशन पहा (${(p['quotes'] as List).length})',
                                  ),
                                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF047857)),
                                ),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    farmerStatusChip(
                      isOpen ? 'OPEN' : strOf(p, ['status'], 'closed').toUpperCase(),
                      isOpen ? const Color(0xFF15803D) : const Color(0xFF64748B),
                    ),
                    if (id.isNotEmpty && isOpen)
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
          if (_filteredBookings.isNotEmpty) ...[
            Text(
              trLang(widget.lang, 'My Bookings', 'मेरी बुकिंग', 'माझ्या बुकिंग'),
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 8),
          ],
          ..._filteredBookings.map(_buildBookingCard),
        ],
      ),
    );
  }

  /// Equipment-owner damage claims filed against the farmer's bookings.
  /// Always visible at the top of My Requests (every filter tab), so the
  /// window exists even when a claim arrives while another tab is selected.
  Widget _buildDamageClaims() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.report_gmailerrorred_rounded, size: 15, color: Color(0xFFB91C1C)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${trLang(widget.lang, 'Damage Claims', 'क्षति दावे', 'नुकसानी दावे')} (${_damageClaims.length})',
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_damageClaims.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              trLang(widget.lang, 'No damage claims filed against your bookings.',
                  'आपकी बुकिंग पर कोई क्षति दावा दर्ज नहीं है।', 'तुमच्या बुकिंगवर कोणतीही नुकसानी दावा नोंदलेला नाही.'),
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
            ),
          )
        else ...[
          ..._damageClaims.map(_buildDamageClaimCard),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildDamageClaimCard(Map<String, dynamic> c) {
    final status = strOf(c, ['status'], 'open');
    final resolved = status == 'resolved';
    final estimate = numOf(c, ['estimatedRepairCostRupees']);
    final deduction = numOf(c, ['confirmedDeductionPaisa']);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7F7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strOf(c, ['equipmentName'], trLang(widget.lang, 'Machinery', 'मशीनरी', 'यंत्र')),
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF7F1D1D)),
                ),
              ),
              farmerStatusChip(
                resolved
                    ? trLang(widget.lang, 'RESOLVED', 'सुलझाया गया', 'सोडवले')
                    : trLang(widget.lang, 'OPEN', 'खुला', 'खुला'),
                resolved ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              '${trLang(widget.lang, 'Incident', 'घटना', 'प्रसंग')}: ${strOf(c, ['incidentDate'])}',
              if (estimate != null) '${trLang(widget.lang, 'Estimated repair', 'अनुमानित मरम्मत', 'अंदाजे दुरुस्ती')}: ₹${estimate.round()}',
              if (deduction != null && deduction > 0)
                '${trLang(widget.lang, 'Deduction', 'कटौती', 'कपात')}: ₹${(deduction / 100).round()}',
            ].join(' · '),
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF7F1D1D)),
          ),
          if (strOf(c, ['description']).isNotEmpty)
            Text('“${strOf(c, ['description'])}”',
                style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF991B1B))),
        ],
      ),
    );
  }

  /// Chat tab — every booking is a conversation with the owner (negotiation
  /// window pre-confirmation, booking room after confirmation + e-sign).
  Widget _buildChatTab() {
    if (_bookings.isEmpty) {
      return farmerEmptyState(
        Icons.forum_outlined,
        trLang(widget.lang, 'No chats yet.', 'अभी कोई चैट नहीं।', 'अजून चॅट नाही.'),
        trLang(
          widget.lang,
          'Send a booking request — the chat window with the owner opens here.',
          'बुकिंग अनुरोध भेजें — मालिक के साथ चैट विंडो यहां खुलेगी।',
          'बुकिंग विनंती पाठवा — मालकासोबतची चॅट विंडो येथे उघडेल.',
        ),
        _accent,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      itemCount: _bookings.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final b = _bookings[i];
        final id = strOf(b, ['id', '_id']);
        final machineName = strOf(b, ['equipmentName', 'name', 'equipment'], 'Machinery Booking');
        final ownerName = strOf(b, ['ownerName', 'owner'], trLang(widget.lang, 'Equipment Owner', 'उपकरण मालिक', 'यंत्र मालक'));
        final status = strOf(b, ['status'], 'pending');
        final busy = _bookingBusyId == id;
        return farmerCard(
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: _accent.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(Icons.agriculture_rounded, size: 18, color: _accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ownerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                    Text(
                      [machineName, strOf(b, ['date']), status].where((e) => e.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: busy ? null : () => _openBookingChat(b),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 13),
                label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> b) {
    final status = strOf(b, ['status'], 'pending');
    final norm = status.toLowerCase().replaceAll(' ', '_');
    final isClosed = _kReqStatusMap['closed']!.contains(norm);
    final isCountered = _kCounteredStatuses.contains(norm);
    final isPending = _kReqStatusMap['pending']!.contains(norm);
    final isCompleted = _kReqStatusMap['completed']!.contains(norm);
    final id = strOf(b, ['id', '_id']);
    final machineName = strOf(b, ['equipmentName', 'name', 'equipment'], 'Machinery Booking');
    final counterRate = numOf(b, ['revisedRateRupees', 'counterRateRupees', 'counteredRateRupees', 'agreedRate']);
    final counterReason = strOf(b, ['counterReason', 'counterNote', 'reason']);
    final busy = _bookingBusyId == id;
    final chipColor = isClosed
        ? const Color(0xFFB91C1C)
        : isCountered
            ? const Color(0xFF7C3AED)
            : _kReqStatusMap['upcoming']!.contains(norm) || isCompleted
                ? const Color(0xFF15803D)
                : const Color(0xFFB45309);

    final infoRows = <(String, String)>[
      (trLang(widget.lang, 'Date', 'तारीख', 'तारखा'), [strOf(b, ['date']), strOf(b, ['slotName'])].where((e) => e.isNotEmpty).join(' · ')),
      if (strOf(b, ['workType']).isNotEmpty || numOf(b, ['workQuantity']) != null)
        (trLang(widget.lang, 'Work', 'काम', 'काम'), [
          strOf(b, ['workType']),
          if (numOf(b, ['workQuantity']) != null)
            '${numOf(b, ['workQuantity'])} ${strOf(b, ['workUnit'], '')}'.trim(),
        ].where((e) => e.isNotEmpty).join(' · ')),
      if (numOf(b, ['priceRupees']) != null)
        (trLang(widget.lang, 'Listed rate', 'सूची दर', 'सूची दर'), '₹${numOf(b, ['priceRupees'])!.round()}'),
      if (strOf(b, ['workLocation']).isNotEmpty)
        (trLang(widget.lang, 'Location', 'स्थान', 'ठिकाण'), strOf(b, ['workLocation'])),
    ].where((r) => r.$2.isNotEmpty).toList();

    return farmerCard(
      borderColor: isCountered ? const Color(0xFFC4B5FD) : const Color(0xFFDDD6FE),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.agriculture_rounded, size: 18, color: _accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  machineName,
                  style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
              ),
              farmerStatusChip(isCountered ? 'Counter' : status, chipColor),
            ],
          ),
          if (infoRows.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < infoRows.length; i++) ...[
                    if (i > 0) const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 86,
                          child: Text(infoRows[i].$1,
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8))),
                        ),
                        Expanded(
                          child: Text(infoRows[i].$2,
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF334155))),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (strOf(b, ['cancellationReason']).isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Cancelled: ${strOf(b, ['cancellationReason'])}',
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFFB91C1C))),
          ],
          if (isCountered) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFDDD6FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    counterRate != null
                        ? '${trLang(widget.lang, 'Owner counter rate', 'मालिक का काउंटर भाव', 'मालकाचा काउंटर दर')}: ₹${counterRate.round()}'
                        : trLang(widget.lang, 'Owner sent a counter offer', 'मालिक ने काउंटर ऑफर भेजा', 'मालकाने काउंटर ऑफर पाठवला'),
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF5B21B6)),
                  ),
                  if (counterReason.isNotEmpty)
                    Text('“$counterReason”',
                        style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF64748B))),
                ],
              ),
            ),
          ],
          if (id.isNotEmpty) ...[
            const Divider(height: 20, color: Color(0xFFF1F5F9)),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.start,
              children: [
                if (!isClosed)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _openBookingChat(b),
                    icon: const Icon(Icons.forum_outlined, size: 14),
                    label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
                    style: _cardBtnStyle(_accent),
                  ),
                if (isCountered) ...[
                  ElevatedButton.icon(
                    onPressed: busy ? null : () => _acceptCounter(b),
                    icon: const Icon(Icons.check_rounded, size: 14),
                    label: Text(trLang(widget.lang, 'Accept Counter', 'काउंटर स्वीकारें', 'काउंटर स्वीकारा')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _declineCounter(b),
                    icon: const Icon(Icons.close_rounded, size: 14),
                    label: Text(trLang(widget.lang, 'Decline Counter', 'काउंटर अस्वीकार', 'काउंटर नाकारा')),
                    style: _cardBtnStyle(const Color(0xFFB91C1C)),
                  ),
                ],
                if (isPending)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _showFarmerCounterDialog(b),
                    icon: const Icon(Icons.request_quote_outlined, size: 14),
                    label: Text(trLang(widget.lang, 'Counter', 'काउंटर', 'काउंटर')),
                    style: _cardBtnStyle(_accent),
                  ),
                if (isPending || _kReqStatusMap['upcoming']!.contains(norm))
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _cancelBooking(b),
                    icon: const Icon(Icons.cancel_outlined, size: 14),
                    label: Text(trLang(widget.lang, 'Cancel Booking', 'बुकिंग रद्द करें', 'बुकिंग रद्द करा')),
                    style: _cardBtnStyle(const Color(0xFFB91C1C)),
                  ),
                if (isCompleted)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _showRateOwnerDialog(b),
                    icon: const Icon(Icons.star_outline_rounded, size: 14),
                    label: Text(trLang(widget.lang, 'Rate owner', 'मालिक को रेट करें', 'मालकाला रेट करा')),
                    style: _cardBtnStyle(const Color(0xFFD97706)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  ButtonStyle _cardBtnStyle(Color color) => OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.4)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
      );

  Future<void> _openBookingChat(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', '_id']);
    final ownerName = strOf(b, ['ownerName', 'owner'], 'Equipment Owner');
    final machineName = strOf(b, ['equipmentName', 'name', 'equipment'], '');
    setState(() => _bookingBusyId = id);
    try {
      var roomId = strOf(b, ['chatRoomId', 'roomId']);
      if (roomId.isEmpty) {
        try {
          roomId = await ApiService.openEquipmentBookingChat(id, persona: 'farmer');
        } on ApiException catch (e) {
          // Locked until confirmation + e-sign → use the pre-confirmation
          // negotiation window so both parties can talk the rate over.
          if (e.code == 'CHAT_LOCKED') {
            roomId = await ApiService.openEquipmentNegotiationChat(id, persona: 'farmer');
          } else {
            rethrow;
          }
        }
      }
      if (!mounted) return;
      if (roomId.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat unlocks once the owner responds to your request.',
              'मालिक के जवाब देने पर चैट खुलती है।', 'मालक उत्तर दिल्यावर चॅट उघडते.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: roomId,
            title: ownerName,
            subtitle: machineName,
            lang: widget.lang,
            accent: _accent,
          ),
        ),
      );
      if (mounted) await _load();
    } on ApiException catch (e) {
      if (!mounted) rethrow;
      if (e.code == 'CHAT_LOCKED') {
        // Confirmed booking whose contract isn't e-signed yet — offer the
        // farmer-side unlock steps (e-sign + retry) instead of a dead end.
        await showEquipmentChatLockedSheet(
          context,
          lang: widget.lang,
          bookingId: id,
          isOwner: false,
          accent: _accent,
          onRetry: () => _openBookingChat(b),
          onChanged: _load,
        );
      } else {
        farmerToast(context, e.message, Colors.red.shade700);
      }
    } finally {
      if (mounted) setState(() => _bookingBusyId = null);
    }
  }

  Future<void> _acceptCounter(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', '_id']);
    setState(() => _bookingBusyId = id);
    try {
      await ApiService.acceptEquipmentCounter(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Counter accepted — booking confirmed at the agreed rate.',
              'काउंटर स्वीकार — तय भाव पर बुकिंग पक्की।', 'काउंटर स्वीकारला — ठरलेल्या दराने बुकिंग निश्चित.'),
          const Color(0xFF15803D),
        );
      }
      await _load();
      // The chat window is expected right after accepting — open it (falls
      // back to the negotiation room if the booking room is still gated on
      // contract e-sign, with the unlock sheet if both refuse).
      if (mounted) await _openBookingChat(b);
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _bookingBusyId = null);
    }
  }

  Future<void> _declineCounter(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', '_id']);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(trLang(widget.lang, 'Decline counter offer?', 'काउंटर ऑफर अस्वीकार करें?', 'काउंटर ऑफर नाकारायचा?'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text(
          trLang(widget.lang,
              'The booking will close and the time slot will be released for other farmers.',
              'बुकिंग बंद हो जाएगी और समय स्लॉट अन्य किसानों के लिए खुल जाएगा।',
              'बुकिंग बंद होईल आणि वेळ स्लॉट इतर शेतकऱ्यांसाठी मोकळा होईल.'),
          style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Keep negotiating', 'बातचीत जारी रखें', 'चर्चा सुरू ठेवा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Decline Counter', 'काउंटर अस्वीकार', 'काउंटर नाकारा')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _bookingBusyId = id);
    try {
      await ApiService.declineEquipmentCounter(id);
      if (mounted) {
        farmerToast(context, trLang(widget.lang, 'Counter declined.', 'काउंटर अस्वीकार किया।', 'काउंटर नाकारला.'),
            Colors.red.shade600);
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _bookingBusyId = null);
    }
  }

  Future<void> _cancelBooking(Map<String, dynamic> b) async {
    final id = strOf(b, ['id', '_id']);
    setState(() => _bookingBusyId = id);
    try {
      final isLocal = _localEquipmentBookings.any((e) => e['id'] == id);
      if (isLocal) {
        _localEquipmentBookings.removeWhere((e) => e['id'] == id);
        setState(() => b['status'] = 'cancelled');
        if (mounted) {
          farmerToast(context, trLang(widget.lang, 'Booking cancelled', 'बुकिंग रद्द हुई', 'बुकिंग रद्द झाली'),
              const Color(0xFFB91C1C));
        }
        await _load();
        return;
      }
      // Server contract: POST /bookings/{id}/cancel (reason optional). Throws
      // ApiException with the server's verbatim reason when the booking
      // state refuses cancellation — no more silent "please try again".
      await ApiService.cancelEquipmentBooking(id);
      setState(() => b['status'] = 'cancelled');
      if (mounted) {
        farmerToast(context, trLang(widget.lang, 'Booking cancelled', 'बुकिंग रद्द हुई', 'बुकिंग रद्द झाली'),
            const Color(0xFFB91C1C));
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _bookingBusyId = null);
    }
  }

  void _showFarmerCounterDialog(Map<String, dynamic> b) {
    final id = strOf(b, ['id', '_id']);
    final current = numOf(b, ['revisedRateRupees', 'priceRupees', 'hourlyRate']);
    final rateCtrl = TextEditingController(
        text: current != null && current > 0 ? current.round().toString() : '');
    final reasonCtrl = TextEditingController();
    var busy = false;
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Counter offer', 'काउंटर ऑफर', 'काउंटर ऑफर'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: rateCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Your proposed rate (₹/hr) *', 'आपका प्रस्तावित भाव (₹/घं.) *', 'तुमचा प्रस्तावित दर (₹/तास) *'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Note (optional)', 'नोट (वैकल्पिक)', 'टीप (ऐच्छिक)')),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      final rate = num.tryParse(rateCtrl.text.trim());
                      if (rate == null || rate <= 0) {
                        setDlg(() => error = trLang(widget.lang, 'Enter a valid rate.', 'मान्य भाव दर्ज करें।', 'वैध दर टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.counterEquipmentBooking(id, {
                          'revisedRateRupees': rate,
                          'rateType': 'hourly',
                          if (reasonCtrl.text.trim().isNotEmpty) 'reason': reasonCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(context, trLang(widget.lang, 'Counter sent to owner.', 'काउंटर मालिक को भेजा गया।', 'काउंटर मालकाकडे पाठवला.'),
                              _accent);
                          await _load();
                        }
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Send Counter', 'काउंटर भेजें', 'काउंटर पाठवा')),
            ),
          ],
        ),
      ),
    );
  }

  void _showRateOwnerDialog(Map<String, dynamic> b) {
    final id = strOf(b, ['id', '_id']);
    var stars = 5;
    final commentCtrl = TextEditingController();
    var saving = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Rate the equipment owner', 'मालिक को रेट करें', 'मालकाला रेट करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    onPressed: saving ? null : () => setDlg(() => stars = i + 1),
                    icon: Icon(i < stars ? Icons.star_rounded : Icons.star_border_rounded,
                        color: const Color(0xFFF59E0B), size: 30),
                  ),
                ),
              ),
              TextField(
                controller: commentCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(trLang(widget.lang, 'Review (optional)', 'समीक्षा (वैकल्पिक)', 'आढावा (ऐच्छिक)')),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.white),
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      try {
                        // Server contract: POST /v1/ratings (RatingIn) → 201;
                        // the server 404s/refuses unknown or unratable
                        // bookings — surface that verbatim message.
                        await ApiService.submitRating(
                          bookingKind: 'equipment',
                          bookingId: id,
                          stars: stars,
                          comment: commentCtrl.text.trim(),
                          targetRole: null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Thanks! Your rating was recorded.', 'धन्यवाद! रेटिंग दर्ज हुई।', 'धन्यवाद! रेटिंग नोंदवली.'),
                            _accent,
                          );
                        }
                      } on ApiException catch (e) {
                        setDlg(() => saving = false);
                        if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(trLang(widget.lang, 'Submit Rating', 'रेटिंग सबमिट करें', 'रेटिंग सबमिट करा')),
            ),
          ],
        ),
      ),
    );
  }
}
