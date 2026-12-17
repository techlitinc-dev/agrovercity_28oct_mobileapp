// ==========================================================================
// FARMER PAGE (docs/02) — Mandi Prices / बाजारभाव, web `/farmer/mandi` parity
// Meta strip (Reported / District / Source / Records + Refresh), Prices tab
// (district + Apply, commodity search, mandi/variety/grade filters, sort,
// watchlist toggle, per-row watch star + alert bell) and My Alerts tab
// (My Price Alerts via /v1/price-alerts + watched commodities).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

const _kAmber = Color(0xFFA16207);

/// Web SORTS verbatim (MandiPricesView.tsx)
const _sorts = [
  ('modal-desc', 'Highest modal price'),
  ('modal-asc', 'Lowest modal price'),
  ('commodity', 'Commodity A–Z'),
  ('mandi', 'Mandi A–Z'),
];

/// Web slugOf — watchlist slugs are derived from the commodity name.
String _slugOf(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return slug.isEmpty ? 'unknown' : slug;
}

class MandiPricesPage extends StatefulWidget {
  final String lang;
  const MandiPricesPage({super.key, this.lang = 'en'});

  @override
  State<MandiPricesPage> createState() => _MandiPricesPageState();
}

class _MandiPricesPageState extends State<MandiPricesPage> {
  bool _isLoading = true;
  bool _isRefreshing = false;
  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic> _meta = {};

  // Filter toolbar (client-side, web boardRows parity) — empty by default
  // (2026-12-17); the live board loads unfiltered until a district is typed.
  final _districtCtrl = TextEditingController();
  String _appliedDistrict = '';
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _mandiFilter = '';
  String _varietyFilter = '';
  String _gradeFilter = '';
  String _sortBy = 'modal-desc';
  bool _watchOnly = false;

  // Tabs
  int _tab = 0;

  // Watchlist (GET/POST/DELETE /v1/mandi/watchlist)
  List<Map<String, dynamic>> _watchlist = [];

  // My Price Alerts (GET/POST/DELETE /v1/price-alerts)
  List<Map<String, dynamic>> _alerts = [];
  bool _loadingAlerts = true;

  String? _notice;
  bool _noticeIsError = false;

  @override
  void initState() {
    super.initState();
    _loadMandi();
    _loadWatchlist();
    _loadAlerts();
  }

  @override
  void dispose() {
    _districtCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  // ---------------- data ----------------

  Future<void> _loadMandi() async {
    if (_rows.isEmpty) setState(() => _isLoading = true);
    final meta = await ApiService.getLiveMandiDataWithMeta(district: _appliedDistrict);
    if (!mounted) return;
    setState(() {
      _meta = meta;
      final list = meta['data'];
      _rows = list is List
          ? List<Map<String, dynamic>>.from(list)
          : <Map<String, dynamic>>[];
      _isLoading = false;
      _isRefreshing = false;
    });
  }

  Future<void> _loadWatchlist() async {
    final items = await ApiService.getMandiWatchlist();
    if (mounted) setState(() => _watchlist = items);
  }

  Future<void> _loadAlerts() async {
    setState(() => _loadingAlerts = true);
    final items = await ApiService.getPriceAlerts();
    if (mounted) {
      setState(() {
        _alerts = items;
        _loadingAlerts = false;
      });
    }
  }

  Future<void> _refreshMandiLive() async {
    setState(() => _isRefreshing = true);
    final meta = await ApiService.refreshLiveMandiData(district: _appliedDistrict);
    if (!mounted) return;
    setState(() {
      _meta = meta;
      final list = meta['data'];
      if (list is List) _rows = List<Map<String, dynamic>>.from(list);
      _isRefreshing = false;
      _noticeIsError = meta['stale'] == true;
      _notice = meta['stale'] == true
          ? 'Upstream refresh failed — showing the last available prices.'
          : 'Prices refreshed from the government feed.';
    });
  }

  void _applyDistrict() {
    final d = _districtCtrl.text.trim();
    if (d.isEmpty || d == _appliedDistrict) return;
    setState(() {
      _appliedDistrict = d;
      _mandiFilter = '';
      _varietyFilter = '';
      _gradeFilter = '';
    });
    _loadMandi();
  }

  // ---------------- watchlist ----------------

  Set<String> get _watchedSlugs =>
      _watchlist.map((w) => strOf(w, ['slug', 'commodity', 'name'])).map(_slugOf).toSet();

  Future<void> _toggleWatch(String rawCommodity) async {
    final slug = _slugOf(rawCommodity);
    final watched = _watchedSlugs.contains(slug);
    final ok = watched
        ? await ApiService.removeMandiWatch(slug)
        : await ApiService.addMandiWatch(rawCommodity);
    if (!mounted) return;
    farmerToast(
      context,
      ok
          ? (watched
              ? _t(en: '$rawCommodity removed from Watchlist', hi: '$rawCommodity वॉचलिस्ट से हटाया गया', mr: '$rawCommodity वॉचलिस्टमधून काढले')
              : _t(en: '$rawCommodity added to Watchlist', hi: '$rawCommodity वॉचलिस्ट में जोड़ा गया', mr: '$rawCommodity वॉचलिस्टमध्ये जोडले'))
          : _t(en: 'Watchlist update failed', hi: 'वॉचलिस्ट अपडेट नहीं हुई', mr: 'वॉचलिस्ट अपडेट झाली नाही'),
      ok ? _kAmber : Colors.red.shade700,
    );
    if (ok) _loadWatchlist();
  }

  // ---------------- price alerts ----------------

  Future<void> _deleteAlert(String id) async {
    final ok = await ApiService.deletePriceAlert(id);
    if (!mounted) return;
    if (ok) {
      setState(() => _alerts.removeWhere((a) => (a['id'] ?? a['alertId'] ?? '').toString() == id));
      farmerToast(context, _t(en: 'Alert deleted', hi: 'अलर्ट हटाया गया', mr: 'अलर्ट हटवला'), _kAmber);
    } else {
      farmerToast(context, _t(en: 'Could not delete the alert', hi: 'अलर्ट नहीं हट सका', mr: 'अलर्ट हटवता आला नाही'), Colors.red.shade700);
    }
  }

  List<String> get _boardCommodities {
    final set = <String>{};
    for (final r in _rows) {
      final c = strOf(r, ['rawCommodity', 'commodity']);
      if (c.isNotEmpty) set.add(c);
    }
    return set.toList()..sort();
  }

  void _openAlertDialog({String crop = '', String mandi = '', num? currentModal}) {
    final cropCtrl = TextEditingController(text: crop);
    final targetCtrl = TextEditingController(
        text: currentModal != null && currentModal > 0 ? '${currentModal.round()}' : '');
    bool saving = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            _t(en: 'Create Mandi Price Alert', hi: 'मंडी भाव अलर्ट बनाएं', mr: 'बाजार भाव अलर्ट तयार करा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    en: 'Get notified when the reported mandi rate crosses your target',
                    hi: 'रिपोर्टेड मंडी भाव आपके लक्ष्य को पार करने पर सूचना पाएं',
                    mr: 'नोंदवलेला बाजार भाव तुमच्या उद्दिष्टापुढे गेला की सूचना मिळेल',
                  ),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: cropCtrl,
                  decoration: farmerInputDeco(
                    _t(en: 'Crop (e.g. Onion)', hi: 'फसल (जैसे प्याज)', mr: 'पीक (उदा. कांदा)'),
                    icon: Icons.grass_rounded,
                  ),
                ),
                if (_boardCommodities.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _boardCommodities.take(8).map((c) {
                      return GestureDetector(
                        onTap: () => setDlg(() => cropCtrl.text = c),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(c, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF475569))),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    _t(en: 'Target price (₹ / quintal)', hi: 'लक्ष्य भाव (₹ / क्विंटल)', mr: 'उद्दिष्ट भाव (₹ / क्विंटल)'),
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
                if (mandi.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${_t(en: 'Mandi', hi: 'मंडी', mr: 'मंडी')}: $mandi',
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_t(en: 'Cancel', hi: 'रद्द करें', mr: 'रद्द करा')),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final c = cropCtrl.text.trim();
                      final target = double.tryParse(targetCtrl.text.trim()) ?? 0;
                      if (c.isEmpty || target <= 0) {
                        farmerToast(
                          ctx,
                          _t(en: 'Enter a crop and a target price above zero.', hi: 'फसल और शून्य से ऊपर लक्ष्य भाव डालें।', mr: 'पीक आणि शून्यपेक्षा जास्त उद्दिष्ट भाव भरा.'),
                          Colors.red.shade700,
                        );
                        return;
                      }
                      setDlg(() => saving = true);
                      final ok = await ApiService.createPriceAlert(
                        crop: c,
                        targetPrice: target,
                        district: strOf(_meta, ['district'], _appliedDistrict),
                        mandi: mandi.isEmpty ? null : mandi,
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      setState(() {
                        _noticeIsError = !ok;
                        _notice = ok
                            ? 'Price alert active for $c at ₹${target.round()}/quintal.'
                            : _t(en: 'Could not create the alert. Please try again.', hi: 'अलर्ट नहीं बन सका। पुनः प्रयास करें।', mr: 'अलर्ट तयार झाला नाही. पुन्हा प्रयत्न करा.');
                      });
                      if (ok) _loadAlerts();
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: _kAmber,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                saving ? 'Saving…' : _t(en: 'Set Price Alert', hi: 'भाव अलर्ट सेट करें', mr: 'भाव अलर्ट सेट करा'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- derived board ----------------

  List<String> _distinct(String key) {
    final set = <String>{};
    for (final r in _rows) {
      final v = (r[key] ?? '').toString();
      if (v.isNotEmpty) set.add(v);
    }
    return set.toList()..sort();
  }

  List<Map<String, dynamic>> get _boardRows {
    final needle = _query.trim().toLowerCase();
    final watched = _watchedSlugs;
    final list = _rows.where((r) {
      if (needle.isNotEmpty) {
        final name = '${r['rawCommodity'] ?? ''} ${r['commodity'] ?? ''}'.toLowerCase();
        if (!name.contains(needle)) return false;
      }
      if (_mandiFilter.isNotEmpty && r['mandiName'] != _mandiFilter) return false;
      if (_varietyFilter.isNotEmpty && r['variety'] != _varietyFilter) return false;
      if (_gradeFilter.isNotEmpty && r['grade'] != _gradeFilter) return false;
      if (_watchOnly && !watched.contains(_slugOf(strOf(r, ['rawCommodity', 'commodity'])))) {
        return false;
      }
      return true;
    }).toList();
    int byModal(a, b) => ((a['modalPrice'] as num?) ?? 0).compareTo((b['modalPrice'] as num?) ?? 0);
    switch (_sortBy) {
      case 'modal-asc':
        list.sort(byModal);
        break;
      case 'commodity':
        list.sort((a, b) => strOf(a, ['commodity']).compareTo(strOf(b, ['commodity'])));
        break;
      case 'mandi':
        list.sort((a, b) => strOf(a, ['mandiName']).compareTo(strOf(b, ['mandiName'])));
        break;
      default:
        list.sort((a, b) => byModal(b, a));
    }
    return list;
  }

  bool get _anyFilterActive =>
      _query.trim().isNotEmpty ||
      _mandiFilter.isNotEmpty ||
      _varietyFilter.isNotEmpty ||
      _gradeFilter.isNotEmpty ||
      _watchOnly;

  void _clearFilters() {
    setState(() {
      _query = '';
      _searchCtrl.clear();
      _mandiFilter = '';
      _varietyFilter = '';
      _gradeFilter = '';
      _watchOnly = false;
    });
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    final board = _boardRows;
    return FarmerPageScaffold(
      context: context,
      onRefresh: () async => Future.wait([_loadMandi(), _loadWatchlist(), _loadAlerts()]),
      lang: widget.lang,
      title: _t(
        en: 'Mandi Prices (बाजारभाव)',
        hi: 'मंडी भाव (Mandi Prices)',
        mr: 'बाजारभाव (Mandi Prices)',
      ),
      subtitle: _t(
        en: 'Open Govt APMC wholesale auction rates & arrivals',
        hi: 'शासकीय एपीएमसी थोक लिलाव दर एवं आवक',
        mr: 'शासकीय एपीएमसी घाऊक लिलाव दर व आवक',
      ),
      icon: Icons.storefront_rounded,
      iconColor: _kAmber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildMetaStrip(),
          if (_notice != null) ...[
            const SizedBox(height: 8),
            _buildNotice(),
          ],
          const SizedBox(height: 4),
          farmerTabPills(
            tabs: [
              '${_t(en: 'Prices', hi: 'भाव', mr: 'भाव')} (${board.length})',
              '${_t(en: 'My Alerts', hi: 'मेरे अलर्ट', mr: 'माझे अलर्ट')} (${_alerts.length})',
            ],
            selected: _tab,
            color: _kAmber,
            onTap: (i) => setState(() => _tab = i),
          ),
          if (_tab == 1) ..._buildAlertsTab() else ...[
            const SizedBox(height: 6),
            _buildFilterToolbar(),
            const SizedBox(height: 10),
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(color: _kAmber),
                ),
              )
            else if (board.isEmpty)
              farmerEmptyState(
                Icons.storefront_rounded,
                _t(en: 'No records match your filters', hi: 'कोई रिकॉर्ड फ़िल्टर से मेल नहीं खाता', mr: 'फिल्टरशी जुळणारी नोंद नाही'),
                _t(
                  en: 'Try clearing the search or filters above.',
                  hi: 'खोज या फ़िल्टर साफ़ करके देखें।',
                  mr: 'शोध किंवा फिल्टर साफ करून पहा.',
                ),
                _kAmber,
              )
            else
              ...board.map(_buildPriceCard),
          ],
        ],
      ),
    );
  }

  Widget _buildMetaStrip() {
    final reported = strOf(_meta, ['reportedDate'], '—');
    final district = strOf(_meta, ['district'], _appliedDistrict);
    final total = (_meta['total'] as num?)?.toInt() ?? _rows.length;
    final fetchedAt = strOf(_meta, ['fetchedAt']);
    final time = fetchedAt.length >= 16 ? fetchedAt.substring(11, 16) : '';
    return Row(
      children: [
        _metaTile(_t(en: 'Reported', hi: 'रिपोर्ट', mr: 'नोंद'), reported),
        const SizedBox(width: 6),
        _metaTile(_t(en: 'District', hi: 'जिला', mr: 'जिल्हा'), district.isEmpty ? '—' : district),
        const SizedBox(width: 6),
        _metaTile(_t(en: 'Source', hi: 'स्रोत', mr: 'स्रोत'), 'Government open data'),
        const SizedBox(width: 6),
        _metaTile(
          _t(en: 'Records', hi: 'रिकॉर्ड', mr: 'नोंदी'),
          time.isEmpty ? '$total' : '$total · $time',
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: _t(en: 'Refresh', hi: 'रिफ्रेश', mr: 'रीफ्रेश'),
          child: InkWell(
            onTap: _isRefreshing ? null : _refreshMandiLive,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFFEFCE8),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFEF08A)),
              ),
              child: _isRefreshing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _kAmber),
                    )
                  : const Icon(Icons.sync_rounded, size: 16, color: _kAmber),
            ),
          ),
        ),
      ],
    );
  }

  Widget _metaTile(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.w900, color: const Color(0xFF94A3B8), letterSpacing: 0.4),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotice() {
    final color = _noticeIsError ? const Color(0xFFB45309) : const Color(0xFF15803D);
    final bg = _noticeIsError ? const Color(0xFFFFFBEB) : const Color(0xFFF0FDF4);
    final border = _noticeIsError ? const Color(0xFFFDE68A) : const Color(0xFFBBF7D0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            _noticeIsError ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(_notice!, style: GoogleFonts.inter(fontSize: 10.5, color: color)),
          ),
          GestureDetector(
            onTap: () => setState(() => _notice = null),
            child: Icon(Icons.close_rounded, size: 14, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToolbar() {
    final mandis = _distinct('mandiName');
    final varieties = _distinct('variety');
    final grades = _distinct('grade');
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // District + Apply
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _districtCtrl,
                  onSubmitted: (_) => _applyDistrict(),
                  decoration: farmerInputDeco(
                    _t(en: 'District', hi: 'जिला', mr: 'जिल्हा'),
                    hint: _t(en: 'e.g. Nashik', hi: 'जैसे नाशिक', mr: 'उदा. नाशिक'),
                    icon: Icons.location_on_outlined,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _applyDistrict,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kAmber,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                child: Text('Apply', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Search commodity
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: farmerInputDeco('Search commodity… / पीक शोधा', icon: Icons.search_rounded).copyWith(
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () => setState(() {
                        _query = '';
                        _searchCtrl.clear();
                      }),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          // Mandi / Variety / Grade filters
          Row(
            children: [
              Expanded(child: _filterDropdown('All mandis', _mandiFilter, mandis, (v) => setState(() => _mandiFilter = v))),
              const SizedBox(width: 6),
              Expanded(child: _filterDropdown('All varieties', _varietyFilter, varieties, (v) => setState(() => _varietyFilter = v))),
              const SizedBox(width: 6),
              Expanded(child: _filterDropdown('All grades', _gradeFilter, grades, (v) => setState(() => _gradeFilter = v))),
            ],
          ),
          const SizedBox(height: 8),
          // Sort + watchlist toggle + clear
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _sortBy,
                  isDense: true,
                  isExpanded: true,
                  decoration: farmerInputDeco(_t(en: 'Sort by', hi: 'क्रम', mr: 'क्रम')),
                  items: _sorts
                      .map((s) => DropdownMenuItem(
                            value: s.$1,
                            child: Text(s.$2, style: GoogleFonts.inter(fontSize: 11), overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _sortBy = v ?? 'modal-desc'),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: _t(en: 'Show only your watchlist', hi: 'केवल वॉचलिस्ट दिखाएं', mr: 'फक्त वॉचलिस्ट दाखवा'),
                child: InkWell(
                  onTap: () => setState(() => _watchOnly = !_watchOnly),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                    decoration: BoxDecoration(
                      color: _watchOnly ? const Color(0xFFFBBF24) : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _watchOnly ? const Color(0xFFFBBF24) : const Color(0xFFCBD5E1)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star_rounded, size: 14, color: _watchOnly ? Colors.white : _kAmber),
                        const SizedBox(width: 4),
                        Text(
                          'Watchlist (${_watchlist.length})',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: _watchOnly ? Colors.white : _kAmber,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_anyFilterActive) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _clearFilters,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 14, color: Color(0xFFE11D48)),
                label: Text(
                  _t(en: 'Clear filters', hi: 'फ़िल्टर साफ़ करें', mr: 'फिल्टर साफ करा'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFE11D48)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _filterDropdown(String allLabel, String value, List<String> options, ValueChanged<String> onChanged) {
    return DropdownButtonFormField<String>(
      initialValue: options.contains(value) ? value : '',
      isDense: true,
      isExpanded: true,
      decoration: farmerInputDeco(allLabel),
      items: [
        DropdownMenuItem(value: '', child: Text(allLabel, style: GoogleFonts.inter(fontSize: 11), overflow: TextOverflow.ellipsis)),
        ...options.map((o) => DropdownMenuItem(
              value: o,
              child: Text(o, style: GoogleFonts.inter(fontSize: 11), overflow: TextOverflow.ellipsis),
            )),
      ],
      onChanged: (v) => onChanged(v ?? ''),
    );
  }

  Widget _buildPriceCard(Map<String, dynamic> item) {
    final isUp = item['isUp'] == true;
    final trendColor = isUp ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    final modalPrice = item['modalPrice'] ?? 0;
    final minPrice = item['minPrice'] ?? modalPrice;
    final maxPrice = item['maxPrice'] ?? modalPrice;
    final variety = (item['variety'] ?? '').toString();
    final grade = (item['grade'] ?? '').toString();
    final rawCommodity = strOf(item, ['rawCommodity', 'commodity']);
    final mandiName = strOf(item, ['mandiName'], strOf(item, ['market']));
    final watched = _watchedSlugs.contains(_slugOf(rawCommodity));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE047), width: 1.2),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strOf(item, ['commodity'], '—'),
                      style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strOf(item, ['market'], mandiName),
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: watched
                    ? _t(en: 'Remove from Watchlist', hi: 'वॉचलिस्ट से हटाएं', mr: 'वॉचलिस्टमधून काढा')
                    : _t(en: 'Add to Watchlist', hi: 'वॉचलिस्ट में जोड़ें', mr: 'वॉचलिस्टमध्ये जोडा'),
                onPressed: () => _toggleWatch(rawCommodity),
                icon: Icon(
                  watched ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 20,
                  color: _kAmber,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              IconButton(
                tooltip: _t(en: 'Set price alert', hi: 'भाव अलर्ट सेट करें', mr: 'भाव अलर्ट सेट करा'),
                onPressed: () => _openAlertDialog(
                  crop: rawCommodity,
                  mandi: mandiName,
                  currentModal: (item['modalPrice'] as num?)?.toDouble(),
                ),
                icon: const Icon(Icons.add_alert_rounded, size: 19, color: Color(0xFF0F766E)),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              const SizedBox(width: 2),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₹$modalPrice',
                    style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900, color: const Color(0xFF1E293B)),
                  ),
                  Text(
                    strOf(item, ['unit'], '₹/Qtl'),
                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                  ),
                ],
              ),
            ],
          ),
          if (variety.isNotEmpty || grade.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                if (variety.isNotEmpty)
                  Text(
                    '${_t(en: 'Variety', hi: 'किस्म', mr: 'प्रकार')}: $variety',
                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                  ),
                if (variety.isNotEmpty && grade.isNotEmpty) const SizedBox(width: 6),
                if (grade.isNotEmpty)
                  Text(
                    '${_t(en: 'Grade', hi: 'ग्रेड', mr: 'दर्जा')}: $grade',
                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                  ),
              ],
            ),
          ],
          const Divider(height: 14, color: Color(0xFFFEF3C7)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    isUp ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                    size: 16,
                    color: trendColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    strOf(item, ['trend']),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: trendColor),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${_t(en: 'Min', hi: 'न्यूनतम', mr: 'किमान')} ₹$minPrice • ${_t(en: 'Max', hi: 'अधिकतम', mr: 'कमाल')} ₹$maxPrice',
                  style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.w700, color: const Color(0xFF92400E)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------- My Alerts tab ----------------

  List<Widget> _buildAlertsTab() {
    return [
      const SizedBox(height: 6),
      farmerCard(
        borderColor: const Color(0xFFFEF08A),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.notifications_active_rounded, color: _kAmber, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_t(en: 'My Price Alerts', hi: 'मेरे भाव अलर्ट', mr: 'माझे अलर्ट')} (${_alerts.length})',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openAlertDialog(),
                  icon: const Icon(Icons.add_rounded, size: 15),
                  label: Text(
                    _t(en: 'New Alert', hi: 'नया अलर्ट', mr: 'नवीन अलर्ट'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kAmber,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _t(
                en: 'Get notified when a reported mandi rate crosses your target.',
                hi: 'रिपोर्टेड मंडी भाव आपके लक्ष्य को पार करने पर सूचना मिलेगी।',
                mr: 'नोंदवलेला बाजार भाव तुमच्या उद्दिष्टापुढे गेला की सूचना मिळेल.',
              ),
              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
            ),
            const SizedBox(height: 10),
            if (_loadingAlerts)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(color: _kAmber),
                ),
              )
            else if (_alerts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Center(
                  child: Text(
                    _t(
                      en: 'No alerts yet — create one and we will watch the market for you.',
                      hi: 'अभी कोई अलर्ट नहीं — एक बनाएं, हम बाज़ार पर नज़र रखेंगे।',
                      mr: 'अजून अलर्ट नाहीत — एक तयार करा, आम्ही बाजारावर लक्ष ठेवू.',
                    ),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                  ),
                ),
              )
            else
              ..._alerts.map(_buildAlertCard),
          ],
        ),
      ),
      if (_watchlist.isNotEmpty) ...[
        Text(
          '${_t(en: 'Watchlist', hi: 'वॉचलिस्ट', mr: 'वॉचलिस्ट')} (${_watchlist.length})',
          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _watchlist.map((w) {
            final name = strOf(w, ['commodity', 'name']);
            final slug = strOf(w, ['slug'], _slugOf(name));
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFEFCE8),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _kAmber),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded, size: 13, color: _kAmber),
                  const SizedBox(width: 5),
                  Text(
                    name,
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: _kAmber),
                  ),
                  const SizedBox(width: 5),
                  GestureDetector(
                    onTap: () async {
                      final ok = await ApiService.removeMandiWatch(slug);
                      if (ok) _loadWatchlist();
                    },
                    child: const Icon(Icons.close_rounded, size: 13, color: Color(0xFFB45309)),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    ];
  }

  Widget _buildAlertCard(Map<String, dynamic> a) {
    final crop = strOf(a, ['crop', 'commodity'], 'Crop');
    final target = (a['targetPrice'] as num?)?.toDouble() ?? 0;
    final above = a['above'] != false;
    final current = (a['currentModal'] as num?)?.toDouble();
    final hit = current != null && target > 0 && (above ? current >= target : current <= target);
    final id = strOf(a, ['id', 'alertId']);
    final district = strOf(a, ['district']);
    final mandi = strOf(a, ['mandi']);
    final place = [district, mandi].where((e) => e.isNotEmpty).join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        crop,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${above ? '≥' : '≤'} ₹${target.round()}/qtl',
                        style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFF475569)),
                      ),
                    ),
                    if (hit) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'HIT',
                          style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.w900, color: const Color(0xFF047857)),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  place.isEmpty
                      ? _t(en: 'All mandis', hi: 'सभी मंडियां', mr: 'सर्व मंड्या')
                      : place,
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF92400E)),
                ),
                if (current != null)
                  Text(
                    '${_t(en: 'Current modal', hi: 'वर्तमान मॉडल', mr: 'सध्याचा मोडल')}: ₹${current.round()}/qtl',
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                  ),
              ],
            ),
          ),
          if (id.isNotEmpty)
            IconButton(
              tooltip: _t(en: 'Delete alert', hi: 'अलर्ट हटाएं', mr: 'अलर्ट हटवा'),
              onPressed: () => _deleteAlert(id),
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
            ),
        ],
      ),
    );
  }
}
