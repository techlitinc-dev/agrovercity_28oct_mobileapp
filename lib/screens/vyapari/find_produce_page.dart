// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Find Produce
// Dynamic produce filters (2026-12-17, user decision — no website parity):
// the old hardcoded chip row (Soybean/Onion/…/Chilli/Other) is replaced by
// "All" + one chip per produce name actually present in the feed
// (`GET /v1/market/lots/browse`, own lots merged with a "Yours" badge),
// filtering client-side; the District / state filter still goes to the
// server (?state=). Lot cards keep the app detail navigation.
// ==========================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';
import 'lot_detail_page.dart';

class FindProducePage extends StatefulWidget {
  final String lang;
  const FindProducePage({super.key, this.lang = 'en'});

  @override
  State<FindProducePage> createState() => _FindProducePageState();
}

class _FindProducePageState extends State<FindProducePage> {
  static const Color _accent = Color(0xFFF57C00);

  /// Filter chips are derived from the actual feed (2026-12-17, user
  /// decision): "All" plus one chip per produce name farmers have really
  /// listed. The old hardcoded Soybean/Onion/…/Chilli row (and its "Other"
  /// bucket) was removed — a crop appears as a filter only when a live lot
  /// exists for it, and filtering is client-side over the merged feed.
  String _crop = 'All';
  List<String> _cropOptions = const ['All'];

  final TextEditingController _stateCtrl = TextEditingController();
  Timer? _stateDebounce;
  bool _loading = true;
  List<Map<String, dynamic>> _lots = [];
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _stateDebounce?.cancel();
    _stateCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final state = _stateCtrl.text.trim();
    // No crop query param — the full feed is fetched once and the dynamic
    // chips filter it client-side (a server ?crop= round-trip per chip is
    // unnecessary and would re-hide the merged own lots).
    final lots = await ApiService.browseMarketLots(
      state: state.isEmpty ? null : state,
    );
    if (!mounted) return;
    setState(() {
      _lots = lots;
      _cropOptions = _deriveCropOptions(lots);
      // The selected produce may have disappeared (sold/withdrawn) —
      // fall back to All instead of an empty filtered board.
      if (_crop != 'All' && !_cropOptions.contains(_crop)) _crop = 'All';
      // browseMarketLots records feed failures (they used to degrade to a
      // bare empty state — indistinguishable from "no lots today").
      _loadError = ApiService.lastLoadError(ApiService.tagMarketBrowse);
      _loading = false;
    });
  }

  /// Distinct produce names in feed order — the dynamic filter row.
  List<String> _deriveCropOptions(List<Map<String, dynamic>> lots) {
    final seen = <String>{};
    final names = <String>['All'];
    for (final l in lots) {
      final name = strOf(l, ['crop', 'commodity', 'title']).trim();
      if (name.isEmpty) continue;
      if (seen.add(name.toLowerCase())) names.add(name);
    }
    return names;
  }

  /// Client-side crop filter (case-insensitive exact name match).
  List<Map<String, dynamic>> get _visibleLots => _crop == 'All'
      ? _lots
      : _lots
          .where((l) =>
              strOf(l, ['crop', 'commodity', 'title']).trim().toLowerCase() ==
              _crop.toLowerCase())
          .toList();

  void _onStateChanged(String _) {
    _stateDebounce?.cancel();
    _stateDebounce = Timer(const Duration(milliseconds: 400), _load);
  }

  @override
  Widget build(BuildContext context) {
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
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: Column(
                  children: [
                    _buildFilters(),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    else if (_loadError != null && _visibleLots.isEmpty)
                      LoadErrorState(
                        message: _loadError!,
                        onRetry: _load,
                        retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
                      )
                    else if (_visibleLots.isEmpty)
                      farmerEmptyState(
                        Icons.search_rounded,
                        trLang(widget.lang, 'No Produce Lots Found', 'कोई उत्पाद लॉट नहीं मिला',
                            'कोणतेही उत्पादन लॉट सापडले नाही'),
                        _crop == 'All'
                            ? trLang(
                                widget.lang,
                                'Try a different district.',
                                'कोई अन्य जिला आज़माएँ।',
                                'वेगळा जिल्हा वापरून पहा.',
                              )
                            : trLang(
                                widget.lang,
                                'No $_crop lots right now — try All.',
                                'अभी कोई $_crop लॉट नहीं — सभी देखें।',
                                'सध्या $_crop लॉट नाही — सर्व पहा.',
                              ),
                        _accent,
                      )
                    else
                      ...[
                        for (final lot in _visibleLots) _buildLotCard(lot),
                      ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final c in _cropOptions)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      c == 'All' ? trLang(widget.lang, 'All', 'सभी', 'सर्व') : c,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _crop == c ? Colors.white : const Color(0xFF7C4A03),
                      ),
                    ),
                    selected: _crop == c,
                    // Client-side filter over the already-loaded feed —
                    // no server round-trip per chip (2026-12-17).
                    onSelected: (_) {
                      if (_crop == c) return;
                      setState(() => _crop = c);
                    },
                    selectedColor: _accent,
                    backgroundColor: const Color(0xFFFFF3E0),
                    side: BorderSide(color: _accent.withValues(alpha: 0.35)),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _stateCtrl,
          onChanged: _onStateChanged,
          textInputAction: TextInputAction.search,
          onEditingComplete: () {
            _stateDebounce?.cancel();
            _load();
          },
          decoration: farmerInputDeco(
            trLang(widget.lang, 'District / state', 'जिला / राज्य', 'जिल्हा / राज्य'),
            hint: trLang(widget.lang, 'e.g. Nashik, Maharashtra', 'जैसे नाशिक, महाराष्ट्र',
                'उदा. नाशिक, महाराष्ट्र'),
            icon: Icons.place_outlined,
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEF6C00), Color(0xFFF57C00), Color(0xFFFB8C00)],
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
                child: const Icon(Icons.search_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Find Produce', 'उत्पाद खोजें', 'उत्पादन शोधा'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Browse farmer produce lots', 'किसानों के उत्पाद लॉट देखें',
                          'शेतकऱ्यांचे उत्पादन लॉट पहा'),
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

  Widget _buildLotCard(Map<String, dynamic> lot) {
    final id = strOf(lot, ['id', 'lotId']);
    final crop = strOf(lot, ['crop', 'commodity', 'title'], '—');
    final variety = strOf(lot, ['variety']);
    final qty = numOf(lot, ['quantityQuintals', 'quantityQuintal', 'quantity']);
    final grade = strOf(lot, ['grade']);
    final reserve = numOf(lot, ['reservePricePerUnit', 'reservePrice', 'pricePerUnit',
        'expectedPricePerQuintal', 'expectedRate']);
    final highest = numOf(lot, ['highestBid', 'highestBidPerUnit']);
    final village = strOf(lot, ['village', 'pickupVillage', 'location']);
    final escrow = lot['escrow'] == true || lot['escrowProtected'] == true;
    // Owner's own lot merged into the feed by browseMarketLots (the server
    // feed hides the caller's own lots — badge it so a farmer checking as
    // vyapari recognizes his own live lot).
    final isOwn = lot['isOwnLot'] == true;
    // Farmer lot photos — buyers see the produce image (2026-12-15; the
    // server returns photos[] with reachable absolute URLs).
    final photos = lot['photos'];
    final photoUrl = photos is List && photos.isNotEmpty
        ? ApiService.absoluteMediaUrl(photos.first.toString())
        : '';

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LotDetailPage(lotId: id, lang: widget.lang)),
        ).then((_) => _load()),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (photoUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  photoUrl,
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    height: 130,
                    color: const Color(0xFFFFF3E0),
                    child: const Center(
                      child: Icon(Icons.image_not_supported_outlined,
                          color: _accent, size: 30),
                    ),
                  ),
                ),
              ),
            if (photoUrl.isNotEmpty) const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.spa_rounded, color: _accent, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$crop${variety.isNotEmpty ? ' · $variety' : ''}',
                        style: GoogleFonts.inter(
                            fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (village.isNotEmpty)
                        Text(village,
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (isOwn)
                  farmerStatusChip(
                    trLang(widget.lang, 'Yours', 'आपका', 'तुमचा'),
                    const Color(0xFF0369A1),
                  ),
                if (escrow) farmerStatusChip('Escrow', const Color(0xFF047857)),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (qty != null) _chip(Icons.scale_rounded, '${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} q'),
                if (grade.isNotEmpty) _chip(Icons.grade_rounded, grade),
                if (reserve != null) _chip(Icons.flag_outlined, '${trLang(widget.lang, 'Reserve', 'रिजर्व', 'रिझर्व')} ₹${reserve.round()}/q'),
                if (highest != null)
                  _chip(Icons.trending_up_rounded, '${trLang(widget.lang, 'Top bid', 'सर्वोच्च बोली', 'सर्वोच्च बोली')} ₹${highest.round()}/q',
                      color: const Color(0xFF047857)),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                trLang(widget.lang, 'View lot & offer →', 'लॉट देखें व ऑफर करें →', 'लॉट पहा व ऑफर करा →'),
                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _accent),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text, {Color? color}) {
    final c = color ?? _accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: c),
          const SizedBox(width: 4),
          Text(text, style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF7C4A03))),
        ],
      ),
    );
  }
}
