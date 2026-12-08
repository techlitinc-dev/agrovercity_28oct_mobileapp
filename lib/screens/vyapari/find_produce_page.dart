// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Find Produce
// Web parity: /vyapari/find-produce — farmer lot discovery: lot cards
// (crop, quantity, grade, reserve price, highest bid), lot detail with the
// offer list and Place Offer. API: GET /v1/market/lots/browse (+detail,
// offers, POST /v1/offers {targetType,targetId,pricePerUnit,quantity}).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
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

  bool _loading = true;
  List<Map<String, dynamic>> _lots = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final lots = await ApiService.browseMarketLots();
    if (!mounted) return;
    setState(() {
      _lots = lots;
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
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : _lots.isEmpty
                        ? farmerEmptyState(
                            Icons.search_rounded,
                            trLang(widget.lang, 'No produce lots right now', 'अभी कोई लॉट नहीं',
                                'सध्या कोणतेही लॉट नाही'),
                            trLang(
                              widget.lang,
                              'Farmer lots open for bidding will appear here.',
                              'बोली के लिए खुले किसान लॉट यहाँ दिखेंगे।',
                              'बोलीसाठी उघडे शेतकरी लॉट येथे दिसतील.',
                            ),
                            _accent,
                          )
                        : Column(
                            children: [
                              for (final lot in _lots) _buildLotCard(lot),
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
                      trLang(widget.lang, 'Farmer lots open for bidding', 'बोली हेतु किसान लॉट',
                          'बोलीसाठी शेतकरी लॉट'),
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

  Widget _buildLotCard(Map<String, dynamic> lot) {
    final id = strOf(lot, ['id', 'lotId']);
    final crop = strOf(lot, ['crop', 'commodity', 'title'], '—');
    final variety = strOf(lot, ['variety']);
    final qty = numOf(lot, ['quantityQuintals', 'quantity']);
    final grade = strOf(lot, ['grade']);
    final reserve = numOf(lot, ['reservePricePerUnit', 'reservePrice', 'pricePerUnit']);
    final highest = numOf(lot, ['highestBid', 'highestBidPerUnit']);
    final village = strOf(lot, ['village', 'pickupVillage', 'location']);
    final escrow = lot['escrow'] == true || lot['escrowProtected'] == true;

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
