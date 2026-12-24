// ==========================================================================
// CUSTOMER PASSBOOK PAGE (docs/09) — canonical label "Customer Passbook"
// Dedicated customer passbook on /v1/milk-seller/* (milk-seller / mcl_ store —
// same store as website MilkSellerDesk /milkSeller/clients and mbill_ bills):
// all customer master fields, instant filters (name/phone/area, customer
// status, date range + presets, delivery status, bill status), summary cards,
// Deliveries / Bills / Payments / Punch calendar tabs, bill detail (summary,
// lineItems, payments + Record payment / Send bill), edit client, record
// delivery, and client-side PDF export via saveBytesToDownloads.
// Website note: web /milkSeller/clients renders MilkSellerDesk's generic
// Clients tab; this screen implements the user's requested passbook + filters.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../../utils/file_download.dart';
import '../../utils/passbook_pdf.dart';
import '../farmer/farmer_page_common.dart';
import 'milk_bill_detail_sheet.dart';
import 'milk_route_observer.dart';

class CustomerPassbookPage extends StatefulWidget {
  final String lang;
  const CustomerPassbookPage({super.key, this.lang = 'en'});

  @override
  State<CustomerPassbookPage> createState() => _CustomerPassbookPageState();
}

class _CustomerPassbookPageState extends State<CustomerPassbookPage> implements RouteAware {
  static const Color _accent = Color(0xFFC68A00);
  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  bool _loading = true;
  List<Map<String, dynamic>> _clients = []; // all (active + archived)
  List<Map<String, dynamic>> _deliveries = [];
  List<Map<String, dynamic>> _bills = [];

  final _searchCtrl = TextEditingController();
  String _selectedClientId = ''; // '' = All customers
  String _clientStatusFilter = 'all'; // all | active | archived
  String _datePreset =
      'all'; // all | today | 7d | thisMonth | lastMonth | custom
  String _fromIso = '';
  String _toIso = '';
  String? _dateError;
  String _deliveryStatus = 'all'; // all | delivered | missed | holiday
  String _billStatus = 'all'; // all | draft | sent | partial | paid
  bool _newestFirst = true;
  bool _showFilters = false;
  bool _showMoreSummary = false;
  int _tab = 0;
  ModalRoute? _route;

  int _rangeReq = 0;

  String _calMonth = '';
  Map<String, dynamic> _calData = {};
  bool _calLoading = false;
  String _calCacheKey = '';
  String? _calScheduledKey;

  @override
  void initState() {
    super.initState();
    _calMonth = _currentMonth();
    _loadInitial();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = ModalRoute.of(context);
    if (_route != r) {
      if (_route != null) milkRouteObserver.unsubscribe(this);
      _route = r;
      if (r is PageRoute<dynamic>) milkRouteObserver.subscribe(this, r);
    }
  }

  @override
  void dispose() {
    milkRouteObserver.unsubscribe(this);
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didPop() {}

  @override
  void didPush() {}

  @override
  void didPushNext() {}

  @override
  void didPopNext() {
    if (!mounted) return;
    _calCacheKey = '';
    _loadInitial(silent: true).then((_) {
      if (mounted && _tab == 3) _maybeLoadCalendar(force: true);
    });
  }

  String _currentMonth() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  String _isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _mmddyyyy(String iso) {
    if (iso.isEmpty) return '—';
    final clean = iso.length >= 10 ? iso.substring(0, 10) : iso;
    final p = clean.split('-');
    if (p.length == 3 && p[0].length == 4) {
      return '${p[1].padLeft(2, '0')}/${p[2].padLeft(2, '0')}/${p[0]}';
    }
    return iso;
  }

  String _monthLabel(String ym) {
    final p = ym.split('-');
    if (p.length == 2) {
      final m = int.tryParse(p[1]) ?? 1;
      if (m >= 1 && m <= 12) return '${_monthNames[m - 1]} ${p[0]}';
    }
    return ym;
  }

  (String, String) _monthRange(String ym) {
    final p = ym.split('-');
    final y = int.tryParse(p.first) ?? DateTime.now().year;
    final m = p.length > 1
        ? (int.tryParse(p[1]) ?? DateTime.now().month)
        : DateTime.now().month;
    final mm = m.clamp(1, 12).toInt();
    final last = DateTime(y, mm + 1, 0).day;
    return (
      '$y-${mm.toString().padLeft(2, '0')}-01',
      '$y-${mm.toString().padLeft(2, '0')}-$last',
    );
  }

  String _qtyStr(num q) => q % 1 == 0 ? q.toStringAsFixed(0) : q.toString();

  String _money(num v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  num _billTotal(Map<String, dynamic> b) {
    final s = b['summary'];
    if (s is Map) {
      final v = numOf(Map<String, dynamic>.from(s), ['totalRupees']);
      if (v != null) return v;
    }
    return numOf(b, ['totalRupees']) ?? 0;
  }

  String _clientNameById(String cid) {
    for (final c in _clients) {
      if (strOf(c, ['id']) == cid) return strOf(c, ['name'], '—');
    }
    return '';
  }

  Map<String, dynamic>? get _selectedClient {
    if (_selectedClientId.isEmpty) return null;
    for (final c in _clients) {
      if (strOf(c, ['id']) == _selectedClientId) return c;
    }
    return null;
  }

  Future<void> _loadInitial({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final req = ++_rangeReq;
    await ApiService.syncMilkVendorClientsToSeller();
    final results = await Future.wait([
      ApiService.getMilkSellerClients(status: 'all'),
      ApiService.getMilkSellerDeliveries(
        fromDate: _fromIso.isEmpty ? null : _fromIso,
        toDate: _toIso.isEmpty ? null : _toIso,
      ),
      ApiService.getMilkSellerBills(),
    ]);
    if (!mounted || req != _rangeReq) return;
    setState(() {
      _clients = results[0];
      _deliveries = results[1];
      _bills = results[2];
      _loading = false;
      _dateError = null;
    });
  }

  Future<void> _loadClientsOnly() async {
    final clients = await ApiService.getMilkSellerClients(status: 'all');
    if (!mounted) return;
    setState(() => _clients = clients);
  }

  Future<void> _loadBillsOnly() async {
    final bills = await ApiService.getMilkSellerBills();
    if (!mounted) return;
    setState(() => _bills = bills);
  }

  Future<void> _loadDeliveriesForRange() async {
    final req = ++_rangeReq;
    final rows = await ApiService.getMilkSellerDeliveries(
      fromDate: _fromIso.isEmpty ? null : _fromIso,
      toDate: _toIso.isEmpty ? null : _toIso,
    );
    if (!mounted || req != _rangeReq) return;
    setState(() => _deliveries = rows);
  }

  Future<void> _applyDatePreset(String preset) async {
    final now = DateTime.now();
    String from = '';
    String to = '';
    if (preset == 'today') {
      from = _isoDay(now);
      to = from;
    } else if (preset == '7d') {
      from = _isoDay(now.subtract(const Duration(days: 6)));
      to = _isoDay(now);
    } else if (preset == 'thisMonth') {
      from = _monthRange(_currentMonth()).$1;
      to = _monthRange(_currentMonth()).$2;
    } else if (preset == 'lastMonth') {
      final prev = DateTime(now.year, now.month - 1, 1);
      final ym = '${prev.year}-${prev.month.toString().padLeft(2, '0')}';
      from = _monthRange(ym).$1;
      to = _monthRange(ym).$2;
    }
    setState(() {
      _datePreset = preset;
      _fromIso = from;
      _toIso = to;
      _dateError = null;
    });
    await _loadDeliveriesForRange();
  }

  Future<void> _pickRangeDate(bool isFrom) async {
    final now = DateTime.now();
    final cur = isFrom ? _fromIso : _toIso;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(cur) ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    final iso = _isoDay(picked);
    final nextFrom = isFrom ? iso : _fromIso;
    final nextTo = isFrom ? _toIso : iso;
    setState(() {
      if (isFrom) {
        _fromIso = iso;
      } else {
        _toIso = iso;
      }
      _datePreset = 'custom';
      if (nextFrom.isNotEmpty &&
          nextTo.isNotEmpty &&
          nextFrom.compareTo(nextTo) > 0) {
        _dateError = 'From date must be on or before To date.';
      } else {
        _dateError = null;
      }
    });
    if (_dateError == null) await _loadDeliveriesForRange();
  }

  void _clearFilters() {
    setState(() {
      _searchCtrl.clear();
      _selectedClientId = '';
      _clientStatusFilter = 'all';
      _datePreset = 'all';
      _fromIso = '';
      _toIso = '';
      _dateError = null;
      _deliveryStatus = 'all';
      _billStatus = 'all';
      _newestFirst = true;
    });
    _loadDeliveriesForRange();
  }

  Set<String> get _scopedClientIds {
    final scopedLifecycle = _clients.where((c) {
      if (_clientStatusFilter == 'all') return true;
      return strOf(c, ['status'], 'active').toLowerCase() ==
          _clientStatusFilter;
    }).toList();
    if (_selectedClientId.isNotEmpty) {
      return {_selectedClientId};
    }
    final q = _searchCtrl.text.trim().toLowerCase();
    return scopedLifecycle
        .where((c) {
          if (q.isEmpty) return true;
          final hay =
              '${strOf(c, ['name'])} ${strOf(c, ['phone'])} ${strOf(c, ['address'])}'
                  .toLowerCase();
          return hay.contains(q);
        })
        .map((c) => strOf(c, ['id']))
        .toSet();
  }

  int get _activeFilterCount {
    var n = 0;
    if (_searchCtrl.text.trim().isNotEmpty) n++;
    if (_clientStatusFilter != 'all') n++;
    if (_datePreset != 'all' || _fromIso.isNotEmpty || _toIso.isNotEmpty) n++;
    if (_deliveryStatus != 'all') n++;
    if (_billStatus != 'all') n++;
    if (!_newestFirst) n++;
    return n;
  }

  bool _dateInRange(String dateIso) {
    final d = dateIso.length >= 10 ? dateIso.substring(0, 10) : dateIso;
    if (_fromIso.isNotEmpty && d.compareTo(_fromIso) < 0) return false;
    if (_toIso.isNotEmpty && d.compareTo(_toIso) > 0) return false;
    return true;
  }

  List<Map<String, dynamic>> get _filteredDeliveries {
    final ids = _scopedClientIds;
    final list = _deliveries.where((r) {
      if (!ids.contains(strOf(r, ['clientId']))) return false;
      if (!_dateInRange(strOf(r, ['date']))) return false;
      if (_deliveryStatus != 'all' &&
          strOf(r, ['status']).toLowerCase() != _deliveryStatus) {
        return false;
      }
      return true;
    }).toList();
    list.sort((a, b) {
      final da = strOf(a, ['date']);
      final db = strOf(b, ['date']);
      final cmp = _newestFirst ? db.compareTo(da) : da.compareTo(db);
      if (cmp != 0) return cmp;
      return strOf(a, ['clientName']).compareTo(strOf(b, ['clientName']));
    });
    return list;
  }

  bool _billOverlapsRange(Map<String, dynamic> b) {
    if (_fromIso.isEmpty && _toIso.isEmpty) return true;
    final month = strOf(b, ['month']);
    final range = month.isNotEmpty ? _monthRange(month) : ('', '');
    final start = strOf(b, ['periodStart'], range.$1);
    final end = strOf(b, ['periodEnd'], range.$2);
    if (_fromIso.isNotEmpty && end.isNotEmpty && end.compareTo(_fromIso) < 0) {
      return false;
    }
    if (_toIso.isNotEmpty && start.isNotEmpty && start.compareTo(_toIso) > 0) {
      return false;
    }
    return true;
  }

  List<Map<String, dynamic>> get _filteredBills {
    final ids = _scopedClientIds;
    final list = _bills.where((b) {
      if (!ids.contains(strOf(b, ['clientId']))) return false;
      if (!_billOverlapsRange(b)) return false;
      if (_billStatus != 'all' &&
          strOf(b, ['status'], 'draft').toLowerCase() != _billStatus) {
        return false;
      }
      return true;
    }).toList();
    list.sort((a, b) => strOf(b, ['month']).compareTo(strOf(a, ['month'])));
    return list;
  }

  List<Map<String, dynamic>> get _itemizedPayments {
    final out = <Map<String, dynamic>>[];
    for (final b in _filteredBills) {
      final p = b['payments'];
      if (p is List) {
        for (final item in p.whereType<Map>()) {
          out.add({
            ...Map<String, dynamic>.from(item),
            '_billId': strOf(b, ['id']),
            '_billRef': strOf(b, ['billNumber'], strOf(b, ['id'])),
            '_clientName': _clientLabelForBill(b),
          });
        }
      }
    }
    return out;
  }

  List<Map<String, dynamic>> get _unitemizedPaidBills {
    final out = <Map<String, dynamic>>[];
    for (final b in _filteredBills) {
      final p = b['payments'];
      final hasItems = p is List && p.isNotEmpty;
      final paid = numOf(b, ['paidAmountRupees']) ?? 0;
      if (!hasItems && paid > 0) out.add(b);
    }
    return out;
  }

  String _clientLabelForBill(Map<String, dynamic> b) {
    final cid = strOf(b, ['clientId']);
    final fromMap = _clientNameById(cid);
    if (fromMap.isNotEmpty) return fromMap;
    return strOf(b, ['clientName'], '—');
  }

  String _deliveryClientName(Map<String, dynamic> r) {
    final direct = strOf(r, ['clientName']);
    if (direct.isNotEmpty) return direct;
    final fromMap = _clientNameById(strOf(r, ['clientId']));
    return fromMap.isEmpty ? '—' : fromMap;
  }

  String _rangeLabel() {
    if (_fromIso.isEmpty && _toIso.isEmpty) return 'All dates';
    final f = _fromIso.isEmpty ? '…' : _mmddyyyy(_fromIso);
    final t = _toIso.isEmpty ? '…' : _mmddyyyy(_toIso);
    return '$f – $t';
  }

  num _paymentAmount(Map<String, dynamic> p) {
    final v = numOf(p, ['amount', 'amountRupees']);
    if (v != null) return v;
    final paisa = numOf(p, ['amountPaisa']);
    return paisa != null ? paisa / 100 : 0;
  }

  String _paymentMethodLabel(String m) {
    switch (m.toLowerCase()) {
      case 'cash':
        return 'Cash';
      case 'upi':
        return 'UPI';
      case 'bank_transfer':
      case 'bank':
        return 'Bank Transfer';
      case 'other':
        return 'Other';
      default:
        return m.isEmpty ? '—' : m;
    }
  }

  String _paymentDate(Map<String, dynamic> p) =>
      _mmddyyyy(strOf(p, ['paidAt', 'date', 'createdAt']));

  Future<void> _maybeLoadCalendar({bool force = false}) async {
    if (_tab != 3 || _selectedClientId.isEmpty) return;
    final key = '$_selectedClientId|$_calMonth';
    if (!force && _calLoading && _calCacheKey == key) return;
    if (!force && !_calLoading && _calCacheKey == key && _calData.isNotEmpty) {
      return;
    }
    _calCacheKey = key;
    setState(() => _calLoading = true);
    final data = await ApiService.getMilkSellerClientCalendar(
      _selectedClientId,
      _calMonth,
    );
    if (!mounted || _calCacheKey != key) return;
    setState(() {
      _calData = data;
      _calLoading = false;
    });
  }

  void _shiftCalMonth(int delta) {
    final p = _calMonth.split('-');
    var y = int.tryParse(p[0]) ?? DateTime.now().year;
    var m = (p.length > 1 ? int.tryParse(p[1]) : 1) ?? 1;
    m += delta;
    if (m < 1) {
      m = 12;
      y--;
    } else if (m > 12) {
      m = 1;
      y++;
    }
    _calMonth = '$y-${m.toString().padLeft(2, '0')}';
    _maybeLoadCalendar(force: true);
  }

  // -------------------------------------------------------------------------
  // Dialogs (create/edit/payment/record — all stay open on server error)
  // -------------------------------------------------------------------------

  void _showBillDetail(Map<String, dynamic> b) {
    showMilkSellerBillDetail(
      context,
      bill: b,
      clients: _clients,
      lang: widget.lang,
      onChanged: () {
        _loadBillsOnly();
        _loadDeliveriesForRange();
      },
    );
  }



  Future<void> _editClientDialog(Map<String, dynamic> c) async {
    final id = strOf(c, ['id']);
    final nameCtrl = TextEditingController(text: strOf(c, ['name']));
    final phoneCtrl = TextEditingController(text: strOf(c, ['phone']));
    final addressCtrl = TextEditingController(text: strOf(c, ['address']));
    final qtyCtrl = TextEditingController(
      text: _qtyStr(numOf(c, ['defaultQuantityLiters']) ?? 0),
    );
    final rateCtrl = TextEditingController(
      text: _qtyStr(numOf(c, ['ratePerLiter']) ?? 0),
    );
    final notesCtrl = TextEditingController(text: strOf(c, ['notes']));
    var slot = strOf(c, ['deliverySlot'], 'Morning');
    if (slot != 'Morning' && slot != 'Evening') slot = 'Morning';
    var milkType = strOf(c, ['milkType'], 'Cow');
    if (!const {'Cow', 'Buffalo', 'Mixed'}.contains(milkType)) milkType = 'Cow';
    var startDate = strOf(c, ['startDate']).isNotEmpty
        ? strOf(c, ['startDate'])
        : _isoDay(DateTime.now());
    var busy = false;
    String? error;
    var savedOk = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Edit ${strOf(c, ['name'])}',
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: farmerInputDeco('Name *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: farmerInputDeco('Phone'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addressCtrl,
                  decoration: farmerInputDeco('Address'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: slot,
                  isExpanded: true,
                  decoration: farmerInputDeco('Delivery Slot'),
                  items: const [
                    DropdownMenuItem(value: 'Morning', child: Text('Morning')),
                    DropdownMenuItem(value: 'Evening', child: Text('Evening')),
                  ],
                  onChanged: (v) => setDlg(() => slot = v ?? 'Morning'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: milkType,
                  isExpanded: true,
                  decoration: farmerInputDeco('Milk Type'),
                  items: const [
                    DropdownMenuItem(value: 'Cow', child: Text('Cow')),
                    DropdownMenuItem(value: 'Buffalo', child: Text('Buffalo')),
                    DropdownMenuItem(value: 'Mixed', child: Text('Mixed')),
                  ],
                  onChanged: (v) => setDlg(() => milkType = v ?? 'Cow'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: farmerInputDeco('Default Qty (L) *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rateCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: farmerInputDeco('Rate ₹/L *'),
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (inner) => InkWell(
                    onTap: () async {
                      final d = await showDatePicker(
                        context: inner,
                        initialDate:
                            DateTime.tryParse(startDate) ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(DateTime.now().year + 5),
                      );
                      if (d != null) setDlg(() => startDate = _isoDay(d));
                    },
                    child: InputDecorator(
                      decoration: farmerInputDeco('Start Date'),
                      child: Text(_mmddyyyy(startDate)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: farmerInputDeco('Notes'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: Colors.red.shade700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
              ),
              onPressed: busy
                  ? null
                  : () async {
                      final qty = num.tryParse(qtyCtrl.text.trim());
                      final rate = num.tryParse(rateCtrl.text.trim());
                      if (nameCtrl.text.trim().isEmpty ||
                          qty == null ||
                          qty <= 0 ||
                          qty > 100 ||
                          rate == null ||
                          rate <= 0) {
                        setDlg(
                          () => error = 'Enter a name, quantity > 0 (max 100) and rate > 0.',
                        );
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.saveMilkSellerClient({
                          'name': nameCtrl.text.trim(),
                          'phone': phoneCtrl.text.trim(),
                          'address': addressCtrl.text.trim(),
                          'deliverySlot': slot,
                          'milkType': milkType,
                          'defaultQuantityLiters': qty,
                          'ratePerLiter': rate,
                          'startDate': startDate,
                          'notes': notesCtrl.text.trim(),
                        }, clientId: id);
                        savedOk = true;
                        if (ctx.mounted) Navigator.pop(ctx);
                      } on ApiException catch (e) {
                        if (ctx.mounted) {
                          setDlg(() {
                            busy = false;
                            error = e.message;
                          });
                        }
                      }
                    },
              child: Text(busy ? 'Saving…' : 'Save Changes'),
            ),
          ],
        ),
      ),
    );
    if (savedOk) {
      await _loadClientsOnly();
      if (mounted) {
        farmerToast(
          context,
          'Client ${nameCtrl.text.trim()} updated.',
          const Color(0xFF047857),
        );
      }
    }
  }

  Future<void> _recordDeliveryForClient(Map<String, dynamic> c) async {
    final cid = strOf(c, ['id']);
    var date = _isoDay(DateTime.now());
    var status = 'delivered';
    final qtyCtrl = TextEditingController(
      text: _qtyStr(numOf(c, ['defaultQuantityLiters']) ?? 0),
    );
    final noteCtrl = TextEditingController();
    var busy = false;
    String? error;
    var okSave = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Record Delivery Entry',
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strOf(c, ['name']),
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 10),
                Builder(
                  builder: (inner) => InkWell(
                    onTap: () async {
                      final d = await showDatePicker(
                        context: inner,
                        initialDate: DateTime.tryParse(date) ?? DateTime.now(),
                        firstDate: DateTime(2024),
                        lastDate: DateTime(DateTime.now().year + 2),
                      );
                      if (d != null) setDlg(() => date = _isoDay(d));
                    },
                    child: InputDecorator(
                      decoration: farmerInputDeco('Date *'),
                      child: Text(_mmddyyyy(date)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  isExpanded: true,
                  decoration: farmerInputDeco('Status'),
                  items: const [
                    DropdownMenuItem(
                      value: 'delivered',
                      child: Text('Delivered'),
                    ),
                    DropdownMenuItem(value: 'missed', child: Text('Missed')),
                    DropdownMenuItem(value: 'holiday', child: Text('Holiday')),
                  ],
                  onChanged: (v) => setDlg(() => status = v ?? 'delivered'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: farmerInputDeco('Liters (blank = default)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: farmerInputDeco('Note'),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: Colors.red.shade700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
              ),
              onPressed: busy
                  ? null
                  : () async {
                      final txt = qtyCtrl.text.trim();
                      final q = txt.isEmpty ? null : num.tryParse(txt);
                      if (status == 'delivered' &&
                          txt.isNotEmpty &&
                          (q == null || q <= 0 || q > 100)) {
                        setDlg(
                          () => error =
                              'Liters must be more than 0 (max 100) or blank.',
                        );
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'clientId': cid,
                          'date': date,
                          'status': status,
                          'note': noteCtrl.text.trim(),
                        };
                        if (status == 'delivered' && q != null) {
                          payload['quantityLiters'] = q;
                        }
                        await ApiService.recordMilkSellerDelivery(payload);
                        okSave = true;
                        if (ctx.mounted) Navigator.pop(ctx);
                      } on ApiException catch (e) {
                        if (ctx.mounted) {
                          setDlg(() {
                            busy = false;
                            error = e.message;
                          });
                        }
                      }
                    },
              child: Text(busy ? 'Saving…' : 'Save Entry'),
            ),
          ],
        ),
      ),
    );
    if (okSave) {
      await _loadDeliveriesForRange();
      if (mounted) {
        farmerToast(context, 'Delivery recorded.', const Color(0xFF047857));
      }
    }
  }

  Future<void> _exportPdf() async {
    final selected = _selectedClient;
    final deliveries = _filteredDeliveries;
    final bills = _filteredBills;

    var delivered = 0, missed = 0, holiday = 0;
    num liters = 0, delValue = 0;
    for (final r in deliveries) {
      final st = strOf(r, ['status']);
      if (st == 'delivered') {
        delivered++;
        liters += numOf(r, ['quantityLiters']) ?? 0;
        delValue += numOf(r, ['amountRupees']) ?? 0;
      } else if (st == 'missed') {
        missed++;
      } else if (st == 'holiday') {
        holiday++;
      }
    }
    num billed = 0, paid = 0;
    for (final b in bills) {
      billed += _billTotal(b);
      paid += numOf(b, ['paidAmountRupees']) ?? 0;
    }
    final balance = billed - paid;

    final headerLines = <String>[
      selected != null
          ? 'Customer: ${strOf(selected, ['name'])}'
          : 'Customer scope: All matching customers (${_scopedClientIds.length})',
      'Range: ${_rangeLabel()}  |  Delivery status: $_deliveryStatus  |  Bill status: $_billStatus',
    ];
    if (selected != null) {
      headerLines.add(
        'Phone: ${strOf(selected, ['phone'], '-')} | Slot: ${strOf(selected, ['deliverySlot'], '-')} | Milk: ${strOf(selected, ['milkType'], '-')} | Default: ${_qtyStr(numOf(selected, ['defaultQuantityLiters']) ?? 0)} L at Rs. ${_money(numOf(selected, ['ratePerLiter']) ?? 0)}/L',
      );
      headerLines.add(
        'Address: ${strOf(selected, ['address'], '-')} | Start: ${_mmddyyyy(strOf(selected, ['startDate']))} | Status: ${strOf(selected, ['status'])}',
      );
    }
    final summaryLines = [
      'Delivered days: $delivered  |  Missed days: $missed  |  Holiday days: $holiday',
      'Milk delivered: ${_qtyStr(liters)} L  |  Delivery value: Rs. ${_money(delValue)}  |  Billed: Rs. ${_money(billed)}  |  Paid: Rs. ${_money(paid)}  |  Bill balance: Rs. ${_money(balance)}',
    ];

    final deliveryRows = <List<String>>[
      for (final r in deliveries)
        [
          _mmddyyyy(strOf(r, ['date'])),
          _deliveryClientName(r),
          strOf(r, ['status']),
          r['status'] == 'delivered'
              ? _qtyStr(numOf(r, ['quantityLiters']) ?? 0)
              : '0',
          numOf(r, ['ratePerLiter']) != null
              ? _money(numOf(r, ['ratePerLiter'])!)
              : '-',
          _money(numOf(r, ['amountRupees']) ?? 0),
          strOf(r, ['note']),
        ],
    ];
    final billRows = <List<String>>[
      for (final b in bills)
        [
          strOf(b, ['billNumber'], strOf(b, ['id'])),
          strOf(b, ['month']),
          _money(_billTotal(b)),
          _money(numOf(b, ['paidAmountRupees']) ?? 0),
          _money(_billTotal(b) - (numOf(b, ['paidAmountRupees']) ?? 0)),
          strOf(b, ['status'], 'draft'),
          strOf(b, ['note']),
        ],
    ];

    final bytes = PassbookPdf.buildDocument(
      title: 'Customer Passbook',
      headerLines: [...headerLines, ...summaryLines],
      sections: [
        PdfTableSection(
          title: 'Deliveries (${deliveryRows.length})',
          headers: const [
            'Date',
            'Customer',
            'Status',
            'Qty (L)',
            'Rate (Rs.)',
            'Amt (Rs.)',
            'Note',
          ],
          widths: const [62, 103, 56, 52, 66, 72, 120],
          rightAlign: const [false, false, false, true, true, true, false],
          rows: deliveryRows,
          footerRow: [
            '',
            'Total',
            '$delivered days',
            _qtyStr(liters),
            '',
            _money(delValue),
            '',
          ],
        ),
        PdfTableSection(
          title: 'Bills (${billRows.length})',
          headers: const [
            'Bill',
            'Month',
            'Total (Rs.)',
            'Paid (Rs.)',
            'Bal (Rs.)',
            'Status',
            'Note',
          ],
          widths: const [120, 56, 72, 68, 73, 50, 92],
          rightAlign: const [false, false, true, true, true, false, false],
          rows: billRows,
          footerRow: [
            'Total',
            '${bills.length}',
            _money(billed),
            _money(paid),
            _money(balance),
            '',
            '',
          ],
        ),
      ],
    );

    final now = DateTime.now();
    final ymd = _isoDay(now);
    final base = selected != null
        ? strOf(selected, ['name'], 'customer')
        : 'all-customers';
    var slug = base.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    slug = slug.replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.isEmpty) slug = 'customer';
    final filename = 'customer-passbook-$slug-$ymd.pdf';

    String? saved;
    try {
      saved = await saveBytesToDownloads(
        filename,
        bytes,
        mimeType: 'application/pdf',
      );
    } catch (_) {
      saved = null;
    }
    if (!mounted) return;
    farmerToast(
      context,
      saved != null
          ? 'Passbook PDF saved to $saved'
          : 'Export cancelled — no PDF was saved.',
      saved != null ? const Color(0xFF047857) : Colors.red.shade700,
    );
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadInitial,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(
                          child: CircularProgressIndicator(color: _accent),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildFiltersCard(),
                          const SizedBox(height: 12),
                          if (_selectedClient != null) ...[
                            _buildProfileCard(_selectedClient!),
                            const SizedBox(height: 12),
                          ],
                          _buildSummarySection(),
                          const SizedBox(height: 12),
                          Builder(
                            builder: (_) {
                              if (_tab == 3 && _selectedClientId.isNotEmpty) {
                                final targetKey =
                                    '$_selectedClientId|$_calMonth';
                                if (_calCacheKey != targetKey &&
                                    _calScheduledKey != targetKey) {
                                  _calScheduledKey = targetKey;
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (!mounted) return;
                                    if (_calCacheKey != targetKey) {
                                      _maybeLoadCalendar(force: true);
                                    }
                                  });
                                }
                              }
                              return const SizedBox.shrink();
                            },
                          ),
                          _buildTabGrid(),
                          const SizedBox(height: 10),
                          _buildTabBody(),
                        ],
                      ),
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
          colors: [Color(0xFF8D6E00), Color(0xFFC68A00), Color(0xFFDAA520)],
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
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(
                        widget.lang,
                        'Customer Passbook',
                        'ग्राहक पासबुक',
                        'ग्राहक पासबुक',
                      ),
                      style: GoogleFonts.inter(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      trLang(
                        widget.lang,
                        'All customer records with filters',
                        'सभी ग्राहक रिकॉर्ड फ़िल्टर के साथ',
                        'सर्व ग्राहक नोंदी फिल्टरसहित',
                      ),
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
              FarmerRefreshButton(onRefresh: _loadClientsOnly, lang: widget.lang),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabGrid() {
    final tabs = [
      'Deliveries (${_filteredDeliveries.length})',
      'Bills (${_filteredBills.length})',
      'Payments (${_itemizedPayments.length})',
      'Punch calendar',
    ];
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      childAspectRatio: 4.4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 0; i < tabs.length; i++)
          Material(
            key: ValueKey('passbookTab_$i'),
            color: _tab == i ? _accent : Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                setState(() => _tab = i);
                if (i == 3) _maybeLoadCalendar();
              },
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _tab == i ? _accent : const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  tabs[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _tab == i ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFiltersCard() {
    final presetKeys = const {'all', 'today', '7d', 'thisMonth', 'lastMonth'};
    final presetValue = presetKeys.contains(_datePreset) ? _datePreset : null;
    final hasClientItem = _clients.any((c) => strOf(c, ['id']) == _selectedClientId);
    return farmerCard(
      padding: const EdgeInsets.all(12),
      borderColor: _accent.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: const ValueKey('passbookCustomerDropdown'),
                  initialValue: hasClientItem ? _selectedClientId : '',
                  isExpanded: true,
                  decoration: farmerInputDeco('Customer', icon: Icons.person_outline_rounded),
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text('All customers', style: GoogleFonts.inter(fontSize: 12)),
                    ),
                    for (final c in _clients)
                      DropdownMenuItem(
                        value: strOf(c, ['id']),
                        child: Text(strOf(c, ['name'], '—'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 12)),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _selectedClientId = v ?? '';
                    if (_selectedClientId.isEmpty) _calCacheKey = '';
                  }),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                child: OutlinedButton.icon(
                  key: const ValueKey('passbookFilterToggle'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () => setState(() => _showFilters = !_showFilters),
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: Text('Filters',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
          if (_activeFilterCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '$_activeFilterCount filter${_activeFilterCount == 1 ? '' : 's'} active · ${_rangeLabel()}',
                style: GoogleFonts.inter(fontSize: 10.5, color: _accent, fontWeight: FontWeight.w600),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: BorderSide(color: _accent.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _exportPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
              label: Text('Export PDF',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
          if (_showFilters) ...[
            const Divider(height: 16, color: Color(0xFFF1F5F9)),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: farmerInputDeco(
                'Search customer (name, phone, area)',
                icon: Icons.search_rounded,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _clientStatusFilter,
              isExpanded: true,
              decoration: farmerInputDeco('Customer status filter'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('All statuses')),
                DropdownMenuItem(value: 'active', child: Text('Active')),
                DropdownMenuItem(value: 'archived', child: Text('Archived')),
              ],
              onChanged: (v) => setState(() => _clientStatusFilter = v ?? 'all'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const ValueKey('passbookDatePresetDropdown'),
              initialValue: presetValue,
              isExpanded: true,
              hint: Text('Custom range', style: GoogleFonts.inter(fontSize: 12)),
              decoration: farmerInputDeco('Date range'),
              items: [
                for (final (key, label) in [
                  ('all', 'All dates'),
                  ('today', 'Today'),
                  ('7d', 'Last 7 days'),
                  ('thisMonth', 'This month'),
                  ('lastMonth', 'Last month'),
                ])
                  DropdownMenuItem(
                    key: ValueKey('passbookDatePreset_$key'),
                    value: key,
                    child: Text(label, style: GoogleFonts.inter(fontSize: 12)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) _applyDatePreset(v);
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    key: const ValueKey('passbookFromDate'),
                    onTap: () => _pickRangeDate(true),
                    child: InputDecorator(
                      decoration: farmerInputDeco('From date'),
                      child: Text(_fromIso.isEmpty ? 'Any date' : _mmddyyyy(_fromIso)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    key: const ValueKey('passbookToDate'),
                    onTap: () => _pickRangeDate(false),
                    child: InputDecorator(
                      decoration: farmerInputDeco('To date'),
                      child: Text(_toIso.isEmpty ? 'Any date' : _mmddyyyy(_toIso)),
                    ),
                  ),
                ),
              ],
            ),
            if (_dateError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_dateError!,
                    style: GoogleFonts.inter(fontSize: 11, color: Colors.red.shade700)),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Showing range: ${_rangeLabel()}',
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _deliveryStatus,
              isExpanded: true,
              decoration: farmerInputDeco('Delivery status filter'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('All delivery statuses')),
                DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                DropdownMenuItem(value: 'missed', child: Text('Missed')),
                DropdownMenuItem(value: 'holiday', child: Text('Holiday')),
              ],
              onChanged: (v) => setState(() => _deliveryStatus = v ?? 'all'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _billStatus,
              isExpanded: true,
              decoration: farmerInputDeco('Bill status filter'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('All bill statuses')),
                DropdownMenuItem(value: 'draft', child: Text('Draft')),
                DropdownMenuItem(value: 'sent', child: Text('Sent')),
                DropdownMenuItem(value: 'partial', child: Text('Partial')),
                DropdownMenuItem(value: 'paid', child: Text('Paid')),
              ],
              onChanged: (v) => setState(() => _billStatus = v ?? 'all'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: OutlinedButton(
                      onPressed: () => setState(() => _newestFirst = !_newestFirst),
                      child: Text(_newestFirst ? 'Newest first' : 'Oldest first',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: OutlinedButton(
                      onPressed: _clearFilters,
                      child: Text('Clear filters',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProfileCard(Map<String, dynamic> c) {
    final status = strOf(c, ['status'], 'active');
    final phone = strOf(c, ['phone']).isEmpty ? '—' : strOf(c, ['phone']);
    final address = strOf(c, ['address']).isEmpty ? '—' : strOf(c, ['address']);
    final cm = c['currentMonth'] is Map
        ? Map<String, dynamic>.from(c['currentMonth'] as Map)
        : null;
    return farmerCard(
      padding: const EdgeInsets.all(12),
      borderColor: _accent.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strOf(c, ['name'], '—'),
                  style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              farmerStatusChip(
                status == 'active' ? 'Active' : 'Archived',
                status == 'active' ? const Color(0xFF047857) : const Color(0xFF64748B),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('$phone · $address',
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            '${strOf(c, ['deliverySlot'], '—')} · ${strOf(c, ['milkType'], '—')} · ${_qtyStr(numOf(c, ['defaultQuantityLiters']) ?? 0)} L · ₹${_money(numOf(c, ['ratePerLiter']) ?? 0)}/L · Start ${_mmddyyyy(strOf(c, ['startDate']))} · Added on ${_mmddyyyy(strOf(c, ['createdAt'], ''))}${strOf(c, ['archivedAt']).isNotEmpty ? ' · Archived on ${_mmddyyyy(strOf(c, ['archivedAt']))}' : ''}',
            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (strOf(c, ['notes']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(strOf(c, ['notes']),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ),
          if (cm != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'This month (${cm['month'] ?? ''}): ${cm['deliveredDays'] ?? 0} delivered · ${cm['missedDays'] ?? 0} missed · ${_qtyStr(numOf(cm, ['liters']) ?? 0)} L · ₹${_money(numOf(cm, ['amountRupees']) ?? 0)}',
                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: _accent),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF334155),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => _editClientDialog(c),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text('Edit client', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => _recordDeliveryForClient(c),
                    icon: const Icon(Icons.add_rounded, size: 15),
                    label: const Text('Record delivery', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummarySection() {
    var delivered = 0, missed = 0, holiday = 0;
    num liters = 0, delValue = 0;
    for (final r in _filteredDeliveries) {
      final st = strOf(r, ['status']);
      if (st == 'delivered') {
        delivered++;
        liters += numOf(r, ['quantityLiters']) ?? 0;
        delValue += numOf(r, ['amountRupees']) ?? 0;
      } else if (st == 'missed') {
        missed++;
      } else if (st == 'holiday') {
        holiday++;
      }
    }
    num billed = 0, paid = 0;
    for (final b in _filteredBills) {
      billed += _billTotal(b);
      paid += numOf(b, ['paidAmountRupees']) ?? 0;
    }
    final stats = <(String, String)>[
      ('Delivered days', '$delivered'),
      ('Missed days', '$missed'),
      ('Holiday days', '$holiday'),
      ('Milk delivered (L)', _qtyStr(liters)),
      ('Delivery value (₹)', '₹${_money(delValue)}'),
      ('Billed (₹)', '₹${_money(billed)}'),
      ('Paid (₹)', '₹${_money(paid)}'),
      ('Bill balance (₹)', '₹${_money(billed - paid)}'),
    ];

    Widget tile(int i) => Expanded(
          child: Container(
            key: ValueKey('passbookStat_$i'),
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _accent.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(stats[i].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent)),
                Text(stats[i].$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
              ],
            ),
          ),
        );

    Widget tileRow(List<int> idx) => Row(
          children: [
            for (var k = 0; k < idx.length; k++) ...[
              if (k > 0) const SizedBox(width: 8),
              tile(idx[k]),
            ],
          ],
        );

    return farmerCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Summary (current filtered view)',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                ),
              ),
              TextButton(
                key: const ValueKey('passbookMoreSummary'),
                onPressed: () => setState(() => _showMoreSummary = !_showMoreSummary),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: Text(
                  _showMoreSummary ? 'Show less' : 'More summary',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: _accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          tileRow(const [3, 0]),
          const SizedBox(height: 8),
          tileRow(const [5, 7]),
          if (_showMoreSummary) ...[
            const SizedBox(height: 8),
            tileRow(const [1, 2]),
            const SizedBox(height: 8),
            tileRow(const [4, 6]),
          ],
        ],
      ),
    );
  }

  Widget _buildTabBody() {
    if (_tab == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_filteredDeliveries.isEmpty)
            _mutedEmpty('No delivery records match the current filters.')
          else
            for (final r in _filteredDeliveries) _buildDeliveryRow(r),
        ],
      );
    }
    if (_tab == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_filteredBills.isEmpty)
            _mutedEmpty('No bills match the current filters.')
          else
            for (final b in _filteredBills) _buildBillCard(b),
        ],
      );
    }
    if (_tab == 2) {
      final items = _itemizedPayments;
      final unitemized = _unitemizedPaidBills;
      final serverPaidSum = _filteredBills.fold<num>(
        0,
        (s, b) => s + (numOf(b, ['paidAmountRupees']) ?? 0),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          farmerCard(
            borderColor: const Color(0xFF047857).withValues(alpha: 0.3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total paid on filtered bills: ₹${_money(serverPaidSum)}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF047857),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Uses the server-paid total on each bill; itemized rows below come from each bill’s payments list.',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          if (items.isEmpty && unitemized.isEmpty)
            _mutedEmpty('No payments recorded for the current filters.'),
          for (var i = 0; i < items.length; i++)
            KeyedSubtree(
              key: ValueKey('passbookPayment_$i'),
              child: farmerCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            strOf(items[i], ['_clientName'], '—'),
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        Text(
                          '₹${_money(_paymentAmount(items[i]))}',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF047857),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_paymentDate(items[i])} · ${_paymentMethodLabel(strOf(items[i], ['method']))} · Bill ${strOf(items[i], ['_billRef'])}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFF475569),
                      ),
                    ),
                    if (strOf(items[i], ['note']).isNotEmpty)
                      Text(
                        strOf(items[i], ['note']),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          for (final b in unitemized)
            farmerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bill total paid (no itemized rows)',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_clientLabelForBill(b)} · Bill ${strOf(b, ['billNumber'], strOf(b, ['id']))} · Paid ₹${_money(numOf(b, ['paidAmountRupees']) ?? 0)} · Updated ${_mmddyyyy(strOf(b, ['updatedAt'], strOf(b, ['sentAt'], '')))}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }
    // Tab 3 — Punch calendar
    if (_selectedClientId.isEmpty) {
      return farmerCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Select one customer above to view their monthly punch calendar.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFF64748B),
            ),
          ),
        ),
      );
    }
    final summary = _calData['summary'] is Map
        ? Map<String, dynamic>.from(_calData['summary'] as Map)
        : <String, dynamic>{};
    final days = _calData['days'] is List
        ? (_calData['days'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : <Map<String, dynamic>>[];
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => _shiftCalMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(
                _monthLabel(_calMonth),
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                onPressed: () => _shiftCalMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          if (_calLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator(color: _accent)),
            )
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                farmerStatusChip(
                  '${summary['deliveredDays'] ?? 0} delivered',
                  const Color(0xFF047857),
                ),
                farmerStatusChip(
                  '${summary['missedDays'] ?? 0} missed',
                  const Color(0xFFB91C1C),
                ),
                farmerStatusChip(
                  '${summary['holidayDays'] ?? 0} holiday',
                  const Color(0xFF0288D1),
                ),
                farmerStatusChip(
                  '${summary['unmarkedDays'] ?? 0} unmarked',
                  const Color(0xFF64748B),
                ),
                farmerStatusChip(
                  '${_qtyStr(numOf(summary, ['totalLiters']) ?? 0)} L',
                  _accent,
                ),
                farmerStatusChip(
                  '₹${_money(numOf(summary, ['totalAmountRupees']) ?? 0)}',
                  const Color(0xFF047857),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 0.85,
              children: [for (final d in days) _buildCalDayCell(d)],
            ),
            const SizedBox(height: 8),
            Text(
              'Tap a day to see its saved record.',
              style: GoogleFonts.inter(
                fontSize: 10.5,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCalDayCell(Map<String, dynamic> d) {
    final date = strOf(d, ['date']);
    final status = strOf(d, ['status'], 'unmarked').toLowerCase();
    final dayNum = date.length >= 10
        ? int.tryParse(date.substring(8, 10)) ?? 0
        : 0;
    final qty = numOf(d, ['quantityLiters']) ?? 0;
    Color bg = const Color(0xFFF8FAFC);
    Color fg = const Color(0xFF64748B);
    if (status == 'delivered') {
      bg = const Color(0xFFD1FAE5);
      fg = const Color(0xFF065F46);
    } else if (status == 'missed') {
      bg = const Color(0xFFFFE4E6);
      fg = const Color(0xFFBE123C);
    } else if (status == 'holiday') {
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0369A1);
    }
    return InkWell(
      onTap: () => _showDayDetail(d),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        key: ValueKey('passbookCalDay_$date'),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.black12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$dayNum',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            if (status == 'delivered')
              Text(
                '${_qtyStr(qty)}L',
                style: GoogleFonts.inter(
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showDayDetail(Map<String, dynamic> d) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          _mmddyyyy(strOf(d, ['date'])),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status: ${strOf(d, ['status'], 'unmarked')}'),
            Text('Litres: ${_qtyStr(numOf(d, ['quantityLiters']) ?? 0)} L'),
            Text('Amount: ₹${_money(numOf(d, ['amountRupees']) ?? 0)}'),
            if (strOf(d, ['note']).isNotEmpty)
              Text('Note: ${strOf(d, ['note'])}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _mutedEmpty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
    ),
  );

  Widget _buildDeliveryRow(Map<String, dynamic> r) {
    final status = strOf(r, ['status'], 'delivered').toLowerCase();
    final label = status == 'delivered'
        ? 'Delivered'
        : status == 'missed'
        ? 'Missed'
        : status == 'holiday'
        ? 'Holiday'
        : status;
    final color = status == 'delivered'
        ? const Color(0xFF047857)
        : status == 'holiday'
        ? const Color(0xFF0288D1)
        : const Color(0xFFB91C1C);
    final rate = numOf(r, ['ratePerLiter']);
    return KeyedSubtree(
      key: ValueKey('passbookDelivery_${strOf(r, ['id'])}'),
      child: farmerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _mmddyyyy(strOf(r, ['date'])),
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                ),
                farmerStatusChip(label, color),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _deliveryClientName(r),
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${_qtyStr(numOf(r, ['quantityLiters']) ?? 0)} L · Rate ${rate != null ? '₹${_money(rate)}' : '—'} · Amount ₹${_money(numOf(r, ['amountRupees']) ?? 0)}',
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF047857),
              ),
            ),
            Text(
              'Note: ${strOf(r, ['note']).isEmpty ? '—' : strOf(r, ['note'])}',
              style: GoogleFonts.inter(
                fontSize: 11,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillCard(Map<String, dynamic> b) {
    final id = strOf(b, ['id']);
    final billNo = strOf(b, ['billNumber']).isNotEmpty
        ? strOf(b, ['billNumber'])
        : id;
    final status = strOf(b, ['status'], 'draft').toLowerCase();
    final total = _billTotal(b);
    final paid = numOf(b, ['paidAmountRupees']) ?? 0;
    final statusColor = status == 'paid'
        ? const Color(0xFF047857)
        : status == 'sent'
        ? const Color(0xFF0369A1)
        : status == 'partial'
        ? const Color(0xFFB45309)
        : const Color(0xFF64748B);
    return KeyedSubtree(
      key: ValueKey('passbookBill_$id'),
      child: InkWell(
        onTap: () => _showBillDetail(b),
        borderRadius: BorderRadius.circular(16),
        child: farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      billNo,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1E293B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  farmerStatusChip(status, statusColor),
                ],
              ),
              if (billNo != id)
                Text(
                  id,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                '${_clientLabelForBill(b)} · Month ${strOf(b, ['month'], '—')}',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Amount ₹${_money(total)} · Paid ₹${_money(paid)} · Balance ₹${_money(total - paid)}',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF047857),
                ),
              ),
              if (strOf(b, ['note']).isNotEmpty)
                Text(
                  'Note: ${strOf(b, ['note'])}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: const Color(0xFF64748B),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
