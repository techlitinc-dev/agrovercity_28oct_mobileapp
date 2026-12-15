// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Tree Plantation
// Web parity: /community/trees (TreePlantationView.tsx) — tabs Plantation
// Stories / NGOs & Free Saplings / Biofuel Crops / Tree Care Guides, search,
// bookmarks, My Plantations strip, sapling-request sheet.
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class TreePlantationPage extends StatefulWidget {
  final String lang;
  const TreePlantationPage({super.key, this.lang = 'en'});

  @override
  State<TreePlantationPage> createState() => _TreePlantationPageState();
}

class _TreePlantationPageState extends State<TreePlantationPage> {
  static const Color _accent = Color(0xFF059669);
  static const _tabIds = ['articles', 'ngos', 'biofuel', 'care'];

  int _tab = 0;
  bool _tabLoading = true;
  bool _personalLoading = true;
  final Map<String, List<Map<String, dynamic>>> _feeds = {};
  List<Map<String, dynamic>> _myRequests = [];
  List<Map<String, dynamic>> _myPlantations = [];
  Set<String> _savedKeys = {};
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadPersonal();
    _loadTab();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPersonal() async {
    final results = await Future.wait([
      ApiService.getMySaplingRequests(),
      ApiService.getMyPlantations(),
      ApiService.getSavedItemsRaw(),
    ]);
    if (!mounted) return;
    setState(() {
      _myRequests = results[0];
      _myPlantations = results[1];
      _savedKeys = results[2]
          .map((i) => '${strOf(i, ['kind'])}:${strOf(i, ['refId'])}')
          .where((k) => !k.endsWith(':'))
          .toSet();
      _personalLoading = false;
    });
  }

  Future<void> _loadTab() async {
    setState(() => _tabLoading = true);
    final rows = await ApiService.getTreeFeed(_tabIds[_tab], q: _searchCtrl.text.trim());
    if (!mounted) return;
    setState(() {
      _feeds[_tabIds[_tab]] = rows;
      _tabLoading = false;
    });
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadPersonal(), _loadTab()]);
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _loadTab);
  }

  bool _isSaved(String kind, Map<String, dynamic> item) =>
      _savedKeys.contains('$kind:${strOf(item, ['id', '_id'])}');

  Future<void> _toggleBookmark(String kind, Map<String, dynamic> item) async {
    final refId = strOf(item, ['id', '_id']);
    if (refId.isEmpty) return;
    final key = '$kind:$refId';
    try {
      if (_savedKeys.contains(key)) {
        await ApiService.unsaveItem(kind, refId);
        setState(() => _savedKeys.remove(key));
        if (mounted) {
          farmerToast(context,
              trLang(widget.lang, 'Removed from your saved items.', 'आपके सहेजे आइटम से हटाया गया।', 'तुमच्या जतन केलेल्या आयटममधून हटवले.'),
              _accent);
        }
      } else {
        await ApiService.saveItem(kind: kind, refId: refId, title: strOf(item, ['title']));
        setState(() => _savedKeys.add(key));
        if (mounted) {
          farmerToast(context,
              trLang(widget.lang, 'Saved to your bookmarks.', 'आपके बुकमार्क में सहेजा गया।', 'तुमच्या बुकमार्कमध्ये जतन केले.'),
              _accent);
        }
      }
    } catch (_) {}
  }

  String get _searchHint {
    final label = [
      trLang(widget.lang, 'plantation stories', 'प्लांटेशन कहानियां', 'वृक्षारोपण गोष्टी'),
      trLang(widget.lang, 'ngos & free saplings', 'एनजीओ व मुफ्त रोपे', 'एनजीओ व मोफत रोपे'),
      trLang(widget.lang, 'biofuel crops', 'बायोफ्यूल फसलें', 'बायोफ्युएल पिके'),
      trLang(widget.lang, 'tree care guides', 'वृक्ष देखभाल गाइड', 'वृक्ष काळजी मार्गदर्शक'),
    ][_tab];
    return trLang(widget.lang, 'Search $label…', '$label खोजें…', '$label शोधा…');
  }

  @override
  Widget build(BuildContext context) {
    final co2 = _myPlantations.fold<num>(
        0, (sum, p) => sum + ((p['estimatedCo2KgPerYear'] is num) ? p['estimatedCo2KgPerYear'] as num : 0));
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadAll,
      lang: widget.lang,
      title: trLang(widget.lang, 'Tree Plantation', 'वृक्षारोपण', 'वृक्षारोपण'),
      subtitle: trLang(
        widget.lang,
        'Stories, free saplings, biofuel crops & care guides',
        'कहानियां, मुफ्त रोपे, बायोफ्यूल फसलें और देखभाल गाइड',
        'गोष्टी, मोफत रोपे, बायोफ्युएल पिके व काळजी मार्गदर्शक',
      ),
      icon: Icons.park_rounded,
      iconColor: const Color(0xFF2E7D32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, label) in [
                  (0, trLang(widget.lang, 'Plantation Stories', 'प्लांटेशन कहानियां', 'वृक्षारोपण गोष्टी')),
                  (1, trLang(widget.lang, 'NGOs & Free Saplings', 'एनजीओ व मुफ्त रोपे', 'एनजीओ व मोफत रोपे')),
                  (2, trLang(widget.lang, 'Biofuel Crops', 'बायोफ्यूल फसलें', 'बायोफ्युएल पिके')),
                  (3, trLang(widget.lang, 'Tree Care Guides', 'वृक्ष देखभाल गाइड', 'वृक्ष काळजी मार्गदर्शक')),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _tab = i);
                        _loadTab();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                        decoration: BoxDecoration(
                          color: _tab == i ? _accent : Colors.white,
                          border: Border.all(color: _tab == i ? _accent : const Color(0xFFE2E8F0)),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(label,
                            style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _tab == i ? Colors.white : const Color(0xFF64748B))),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_myPlantations.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5).withValues(alpha: 0.6),
                border: Border.all(color: const Color(0xFFD1FAE5)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.eco_rounded, size: 18, color: Color(0xFF059669)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${trLang(widget.lang, 'My Plantations', 'मेरे प्लांटेशन', 'माझी वृक्षारोपण')} · ${_myPlantations.length}',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF065F46)),
                        ),
                        Text(
                          '$co2 kg CO₂ ${trLang(widget.lang, 'captured per year', 'प्रति वर्ष अवशोषित', 'दरवर्षी शोषले जाते')}',
                          style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF047857)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            decoration: farmerInputDeco(_searchHint, icon: Icons.search_rounded),
          ),
          const SizedBox(height: 10),
          if (_tabLoading || _personalLoading)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          else ...[
            if (_tab == 0) _articlesTab(),
            if (_tab == 1) _ngosTab(),
            if (_tab == 2) _biofuelTab(),
            if (_tab == 3) _careTab(),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5).withValues(alpha: 0.6),
                border: Border.all(color: const Color(0xFFD1FAE5)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.menu_book_rounded, size: 15, color: Color(0xFF059669)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      trLang(
                        widget.lang,
                        'Every registered plantation counts toward your carbon ledger and Kisan Coins green bonus.',
                        'हर रजिस्टर प्लांटेशन आपके कार्बन लेज़र और किसान कॉइन्स ग्रीन बोनस में गिना जाता है।',
                        'प्रत्येक नोंदणीकृत वृक्षारोपण तुमच्या कार्बन लेजर व किसान कॉइन्स ग्रीन बोनसमध्ये मोजले जाते.',
                      ),
                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF065F46)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _emptyNote(String text) => farmerCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(text,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8))),
        ),
      );

  Widget _bookmarkBtn(String kind, Map<String, dynamic> item) {
    final saved = _isSaved(kind, item);
    return InkWell(
      onTap: () => _toggleBookmark(kind, item),
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: saved ? _accent : Colors.white,
          border: Border.all(color: saved ? _accent : const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(Icons.bookmark_rounded,
            size: 13, color: saved ? Colors.white : const Color(0xFF94A3B8)),
      ),
    );
  }

  List<Map<String, dynamic>> get _rows => _feeds[_tabIds[_tab]] ?? [];

  Widget _articlesTab() {
    if (_rows.isEmpty) {
      return _emptyNote(_searchCtrl.text.trim().isNotEmpty
          ? trLang(widget.lang, 'No plantation stories match "${_searchCtrl.text.trim()}".',
              '"${_searchCtrl.text.trim()}" से कोई कहानी नहीं मिली।', '"${_searchCtrl.text.trim()}" शी कोणतीही गोष्ट जुळत नाही.')
          : trLang(widget.lang, 'Plantation stories are being published — check back after the monsoon drive.',
              'प्लांटेशन कहानियां प्रकाशित हो रही हैं — मानसून ड्राइव के बाद देखें।',
              'वृक्षारोपण गोष्टी प्रसिद्ध होत आहेत — पावसाळी मोहिमेनंतर पहा.'));
    }
    return Column(
      children: _rows.map((a) {
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  farmerStatusChip(strOf(a, ['category', 'tag'], 'Agroforestry').toUpperCase(), _accent),
                  const Spacer(),
                  _bookmarkBtn('article', a),
                ],
              ),
              const SizedBox(height: 6),
              Text(strOf(a, ['title', 'headline'], trLang(widget.lang, 'Plantation story', 'प्लांटेशन कहानी', 'वृक्षारोपण गोष्ट')),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              const SizedBox(height: 4),
              Text(strOf(a, ['body', 'summary', 'excerpt']),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF475569))),
              const SizedBox(height: 4),
              Text(
                '${strOf(a, ['author', 'source'], trLang(widget.lang, 'Green Desk', 'ग्रीन डेस्क', 'ग्रीन डेस्क'))} · ${strOf(a, ['publishedAt', 'createdAt'], '—').split('T').first}',
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _ngosTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_myRequests.isNotEmpty)
          farmerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const Icon(Icons.spa_rounded, size: 14, color: Color(0xFF059669)),
                  const SizedBox(width: 5),
                  Text(trLang(widget.lang, 'My Sapling Requests', 'मेरे रोपे के अनुरोध', 'माझ्या रोपांच्या विनंत्या'),
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                ]),
                const SizedBox(height: 6),
                ..._myRequests.take(6).map((r) => Container(
                      margin: const EdgeInsets.only(bottom: 5),
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${strOf(r, ['species'], trLang(widget.lang, 'Mixed saplings', 'मिश्रित रोपे', 'मिश्र रोपे'))} × ${r['quantity'] ?? 0}',
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                            ),
                          ),
                          Text(
                            '${strOf(r, ['status'], 'requested')} · ${strOf(r, ['createdAt'], '—').split('T').first}',
                            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        if (_rows.isEmpty)
          _emptyNote(_searchCtrl.text.trim().isNotEmpty
              ? trLang(widget.lang, 'No NGO partners match "${_searchCtrl.text.trim()}".',
                  '"${_searchCtrl.text.trim()}" से कोई एनजीओ नहीं मिला।', '"${_searchCtrl.text.trim()}" शी कोणतीही एनजीओ जुळत नाही.')
              : trLang(widget.lang, 'No NGO partners listed for your district yet.',
                  'आपके ज़िले के लिए अभी कोई एनजीओ सूचीबद्ध नहीं।', 'तुमच्या जिल्ह्यासाठी अजून एनजीओ सूचीबद्ध नाहीत.'))
        else
          ..._rows.map((n) {
            final distributed = n['saplingsDistributed'];
            return farmerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              const Icon(Icons.handshake_rounded, size: 14, color: Color(0xFF059669)),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(strOf(n, ['name'], trLang(widget.lang, 'NGO partner', 'एनजीओ पार्टनर', 'एनजीओ भागीदार')),
                                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                              ),
                            ]),
                            Text('${strOf(n, ['district'], '—')}, ${strOf(n, ['state'], '—')}',
                                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
                          ],
                        ),
                      ),
                      if (distributed is num && distributed > 0)
                        farmerStatusChip('$distributed ${trLang(widget.lang, 'saplings given', 'रोपे दिए', 'रोपे दिली')}', _accent),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strOf(n, ['focus', 'description'],
                        trLang(widget.lang, 'Free fruit, timber and boundary plantation saplings for farmers.',
                            'किसानों के लिए मुफ्त फल, लकड़ी और सीमा रोपण के रोपे।', 'शेतकऱ्यांसाठी मोफत फळ, लाकूड व सीमा वृक्षारोपण रोपे.')),
                    style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF475569)),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _openSaplingRequest(n),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(trLang(widget.lang, 'Request Free Saplings', 'मुफ्त रोपे मांगें', 'मोफत रोपे मागवा')),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _biofuelTab() {
    if (_rows.isEmpty) {
      return _emptyNote(_searchCtrl.text.trim().isNotEmpty
          ? trLang(widget.lang, 'No biofuel crops match "${_searchCtrl.text.trim()}".',
              '"${_searchCtrl.text.trim()}" से कोई बायोफ्यूल फसल नहीं।', '"${_searchCtrl.text.trim()}" शी कोणतेही बायोफ्युएल पीक जुळत नाही.')
          : trLang(widget.lang, 'Biofuel crop catalogue loads before the planting season.',
              'बायोफ्यूल फसल कैटलॉग रोपण सीज़न से पहले लोड होता है।', 'बायोफ्युएल पीक कॅटलॉग लागवडीच्या हंगामापूर्वी लोड होते.'));
    }
    return Column(
      children: _rows.map((b) {
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.local_gas_station_rounded, size: 14, color: Color(0xFFB45309)),
                const SizedBox(width: 5),
                Text(strOf(b, ['crop', 'name'], trLang(widget.lang, 'Biofuel crop', 'बायोफ्यूल फसल', 'बायोफ्युएल पीक')),
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              ]),
              const SizedBox(height: 4),
              Text(strOf(b, ['description', 'notes'],
                      trLang(widget.lang, 'High-biomass plantation crop with buyback support.',
                          'बायबैक सहायता वाली उच्च-बायोमास फसल।', 'बायबॅक सहाय्य असलेले उच्च-बायोमास पीक.')),
                  style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF475569))),
              const SizedBox(height: 4),
              Text(
                '${trLang(widget.lang, 'Yield', 'उपज', 'उत्पादन')}: ${strOf(b, ['yield', 'expectedYield'], '—')} · ${trLang(widget.lang, 'Buyback', 'बायबैक', 'बायबॅक')}: ${strOf(b, ['buybackPrice'], 'MSP-linked')}',
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _careTab() {
    if (_rows.isEmpty) {
      return _emptyNote(_searchCtrl.text.trim().isNotEmpty
          ? trLang(widget.lang, 'No care guides match "${_searchCtrl.text.trim()}".',
              '"${_searchCtrl.text.trim()}" से कोई गाइड नहीं मिली।', '"${_searchCtrl.text.trim()}" शी कोणतेही मार्गदर्शक जुळत नाही.')
          : trLang(widget.lang, 'Care guides are on the way.', 'देखभाल गाइड आ रही हैं।', 'काळजी मार्गदर्शक येत आहेत.'));
    }
    return Column(
      children: _rows.map((g) {
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.water_drop_rounded, size: 14, color: Color(0xFF0288D1)),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(strOf(g, ['title'], trLang(widget.lang, 'Care guide', 'देखभाल गाइड', 'काळजी मार्गदर्शक')),
                        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  ),
                  _bookmarkBtn('tree', g),
                ],
              ),
              const SizedBox(height: 4),
              Text(strOf(g, ['body', 'summary', 'tips', 'instructions']),
                  style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF475569))),
              if (strOf(g, ['species', 'tree']).isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('${trLang(widget.lang, 'Species', 'प्रजाति', 'प्रजाती')}: ${strOf(g, ['species', 'tree'])}',
                    style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  void _openSaplingRequest(Map<String, dynamic> ngo) {
    final speciesCtrl = TextEditingController();
    // Empty by default (2026-12-15) — the farmer types the quantity.
    final qtyCtrl = TextEditingController();
    String purpose = 'boundary-plantation';
    var busy = false;
    final purposes = <(String, String)>[
      ('boundary-plantation', trLang(widget.lang, 'Boundary plantation', 'सीमा रोपण', 'सीमा वृक्षारोपण')),
      ('farm-forestry', trLang(widget.lang, 'Farm forestry block', 'फार्म वानिकी ब्लॉक', 'शेत वानिकी ब्लॉक')),
      ('orchard', trLang(widget.lang, 'Fruit orchard', 'फल बाग', 'फळ बाग')),
      ('biofuel', trLang(widget.lang, 'Biofuel plot', 'बायोफ्यूल प्लॉट', 'बायोफ्युएल प्लॉट')),
      ('community', trLang(widget.lang, 'Village green drive', 'गांव हरित अभियान', 'गाव हरित मोहीम')),
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            '${trLang(widget.lang, 'Request saplings', 'रोपे मांगें', 'रोपे मागवा')} — ${strOf(ngo, ['name'], 'NGO')}',
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  trLang(
                    widget.lang,
                    'Free saplings are dispatched during the monsoon and winter planting windows.',
                    'मुफ्त रोपे मानसून और सर्दी के रोपण समय में भेजे जाते हैं।',
                    'मोफत रोपे पावसाळा व हिवाळी लागवडीच्या कालावधीत पाठवली जातात.',
                  ),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: speciesCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Species (optional)', 'प्रजाति (वैकल्पिक)', 'प्रजाती (ऐच्छिक)'),
                    hint: trLang(widget.lang, 'e.g. Neem, Mango, Bamboo', 'जैसे नीम, आम, बांस', 'उदा. कडुलिंब, आंबा, बांबू'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Quantity', 'मात्रा', 'संख्या'), hint: trLang(widget.lang, 'e.g. 25', 'जैसे 25', 'उदा. 25')),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: purpose,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Purpose', 'उद्देश', 'उद्देश')),
                  items: purposes
                      .map((p) => DropdownMenuItem(value: p.$1, child: Text(p.$2, style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => setDlg(() => purpose = v ?? purpose),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (speciesCtrl.text.trim().isEmpty ||
                          (int.tryParse(qtyCtrl.text) ?? 0) <= 0) {
                        farmerToast(
                          ctx,
                          trLang(widget.lang, 'Enter the species and a quantity above zero.',
                              'प्रजाति और शून्य से अधिक मात्रा लिखें।', 'प्रजाती व शून्याहून जास्त संख्या लिहा.'),
                          Colors.red.shade700,
                        );
                        return;
                      }
                      setDlg(() => busy = true);
                      try {
                        await ApiService.requestTreeSaplings(
                          strOf(ngo, ['id', 'ngoId']),
                          species: speciesCtrl.text.trim(),
                          quantity: int.parse(qtyCtrl.text.trim()),
                          purpose: purpose,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(
                              widget.lang,
                              'Sapling request sent to ${strOf(ngo, ['name'], 'the NGO')}. They confirm dispatch via SMS.',
                              '${strOf(ngo, ['name'], 'एनजीओ')} को रोपे का अनुरोध भेजा गया। वे SMS से पुष्टि करेंगे।',
                              '${strOf(ngo, ['name'], 'एनजीओ')} ला रोपांची विनंती पाठवली. ते SMS ने पुष्टी करतील.',
                            ),
                            _accent,
                          );
                        }
                        await _loadPersonal();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                      }
                    },
              child: Text(busy
                  ? trLang(widget.lang, 'Submitting…', 'सबमिट हो रहा है…', 'सबमिट होत आहे…')
                  : trLang(widget.lang, 'Submit Request', 'अनुरोध सबमिट करें', 'विनंती सबमिट करा')),
            ),
          ],
        ),
      ),
    );
  }
}
