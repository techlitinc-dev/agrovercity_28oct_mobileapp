// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Mandi Prices
// Web parity: /vyapari/mandi — vyapari rates board, live mandi prices and
// crop compare. API: GET /v1/mandi/vyapari-rates ({data,cachedAt}),
// /v1/mandi/compare?crop= (422 without crop), live board (reuse
// getLiveMandiData). Movers is 501 server-side → honest degrade banner.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class VyapariMandiPricesPage extends StatefulWidget {
  final String lang;
  const VyapariMandiPricesPage({super.key, this.lang = 'en'});

  @override
  State<VyapariMandiPricesPage> createState() => _VyapariMandiPricesPageState();
}

class _VyapariMandiPricesPageState extends State<VyapariMandiPricesPage> {
  static const Color _accent = Color(0xFFF57C00);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _vyapariRates = [];
  List<Map<String, dynamic>> _live = [];
  final TextEditingController _cropCtrl = TextEditingController();
  Map<String, dynamic> _compare = {};
  bool _compareLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getVyapariRates(),
      ApiService.getLiveMandiData(),
    ]);
    if (!mounted) return;
    setState(() {
      _vyapariRates = results[0];
      _live = results[1];
      _loading = false;
    });
  }

  Future<void> _runCompare() async {
    final crop = _cropCtrl.text.trim();
    if (crop.isEmpty) return;
    setState(() {
      _compareLoading = true;
      _compare = {};
    });
    final d = await ApiService.getMandiCompare(crop);
    if (!mounted) return;
    setState(() {
      _compare = d;
      _compareLoading = false;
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
              trLang(widget.lang, 'Vyapari Rates', 'व्यापारी भाव', 'व्यापारी भाव'),
              trLang(widget.lang, 'Live Mandi', 'लाइव मंडी', 'थेट बाजार'),
              trLang(widget.lang, 'Compare', 'तुलना', 'तुलना'),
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
                    : switch (_tab) {
                        0 => _buildRates(),
                        1 => _buildLive(),
                        _ => _buildCompare(),
                      },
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
                child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Mandi Prices', 'मंडी भाव', 'बाजार भाव'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Rates board · live prices · compare', 'भाव पट्टी · लाइव · तुलना',
                          'भाव फळी · थेट · तुलना'),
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

  Widget _buildRates() {
    if (_vyapariRates.isEmpty) {
      return farmerEmptyState(
        Icons.storefront_outlined,
        trLang(widget.lang, 'No vyapari rates yet', 'अभी कोई व्यापारी भाव नहीं',
            'अजून कोणतेही व्यापारी भाव नाही'),
        trLang(widget.lang, 'Rates posted by traders appear here once the board has data.',
            'व्यापारियों के भाव यहाँ दिखेंगे।', 'व्यापाऱ्यांचे भाव येथे दिसतील.'),
        _accent,
      );
    }
    return Column(
      children: [
        for (final r in _vyapariRates)
          farmerCard(
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.trending_up_rounded, color: _accent, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strOf(r, ['commodity', 'crop', 'name'], '—'),
                    style: GoogleFonts.inter(
                        fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                  ),
                ),
                Text(
                  '₹${(numOf(r, ['rate', 'price', 'modalPrice']) ?? 0).round()}/q',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: _accent),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildLive() {
    if (_live.isEmpty) {
      return farmerEmptyState(
        Icons.trending_up_rounded,
        trLang(widget.lang, 'Live board is empty', 'लाइव बोर्ड खाली है', 'थेट फळी रिकामी आहे'),
        trLang(widget.lang, 'Government mandi rates will appear here.',
            'सरकारी मंडी भाव यहाँ दिखेंगे।', 'शासकीय बाजार भाव येथे दिसतील.'),
        _accent,
      );
    }
    return Column(
      children: [
        for (final r in _live.take(40))
          farmerCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r['commodity'] ?? r['rawCommodity'] ?? '—'} · ${r['market'] ?? r['mandi'] ?? ''}',
                        style: GoogleFonts.inter(
                            fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${r['district'] ?? ''} · ${r['arrivalDate'] ?? r['date'] ?? ''}',
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${r['modalPrice'] ?? r['modal'] ?? '—'}/q',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF047857)),
                    ),
                    if (r['minPrice'] != null && r['maxPrice'] != null)
                      Text(
                        '₹${r['minPrice']}–${r['maxPrice']}',
                        style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCompare() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _cropCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Crop (e.g. Onion)', 'फसल (जैसे प्याज)', 'पीक (उदा. कांदा)'),
                  icon: Icons.spa_outlined,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: _compareLoading ? null : _runCompare,
              child: Text(trLang(widget.lang, 'Compare', 'तुलना', 'तुलना'),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_compareLoading)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: Center(child: CircularProgressIndicator(color: _accent)),
          )
        else if (_compare.isEmpty)
          farmerEmptyState(
            Icons.compare_arrows_rounded,
            trLang(widget.lang, 'Enter a crop to compare mandi prices', 'तुलना हेतु फसल दर्ज करें',
                'तुलनेसाठी पीक टाका'),
            trLang(widget.lang, 'Compares the same crop across mandis and districts.',
                'एक ही फसल अलग-अलग मंडियों में तुलें।', 'तेव्हाज पीक विविध बाजारांत तुला.'),
            _accent,
          )
        else
          farmerCard(
            borderColor: _accent.withValues(alpha: 0.25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in _compare.entries.where((e) => e.value != null).take(12))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(
                            e.key.replaceAll(RegExp(r'(?<!^)(?=[A-Z])'), ' '),
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            e.value is List ? (e.value as List).join(', ') : e.value.toString(),
                            style: GoogleFonts.inter(
                                fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
