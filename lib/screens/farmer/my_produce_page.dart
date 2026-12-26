// ==========================================================================
// FARMER PAGE (docs/02) — My Produce / माझे उत्पादन, web `/farmer/lots` parity
// "Post New Produce Lot" form: crop search (crops-suggest catalog), variety,
// quantity, quality grade, expected price, village/taluka, harvest date,
// pickup gate, produce photo upload → POST /v1/market/lots (LotRequest).
// ==========================================================================

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/media_picker_sheet.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../../widgets/rating_dialog.dart';
import '../chat/chat_thread_page.dart';
import 'book_vehicle_page.dart';
import 'farmer_page_common.dart';

class MyProducePage extends StatefulWidget {
  final String lang;

  /// Web `/farmer/lots?bookTransport=true` — pick a lot to book transport for;
  /// each lot card shows a prominent "Book Transport" button.
  final bool pickForTransport;

  const MyProducePage({super.key, this.lang = 'en', this.pickForTransport = false});

  @override
  State<MyProducePage> createState() => _MyProducePageState();
}

class _MyProducePageState extends State<MyProducePage> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _lots = [];
  List<Map<String, dynamic>> _buyerLeads = [];
  // lotId → live offers count from GET /v1/market/lots/{id}/offers analytics
  // (2026-12-24: the lot doc never carries offer fields for lot targets, so
  // counts are fetched per open lot after load).
  final Map<String, int> _offerCounts = {};
  // 2026-12-25: set when a board-count read fails — surfaced under the lots
  // with a Retry tap (never a silent fake "no offers" again).
  String? _offerCountsError;
  String _leadFilter = 'all';
  String? _busyId;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadLots();
  }

  Future<void> _loadLots() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    final results = await Future.wait([
      ApiService.getSellProduceLots(),
      ApiService.getLeadsMine(filter: 'received', source: 'lot', status: 'all'),
    ]);
    if (mounted) {
      setState(() {
        // Dedupe by lot id — a create-then-refresh (or any retried load)
        // must never render the same physical lot twice (2026-12-15).
        final byId = <String, Map<String, dynamic>>{};
        for (final l in results[0]) {
          byId[strOf(l, ['id', 'lotId'], 'k${byId.length}')] = l;
        }
        _lots = byId.values.toList();
        _buyerLeads = results[1];
        _loadError = ApiService.lastLoadError(ApiService.tagFarmerProduce);
        _isLoading = false;
      });
      _refreshOfferCounts();
    }
  }

  /// Live offers count per OPEN lot — GET /v1/market/lots/{id}/offers returns
  /// `analytics.totalOffers`; failures (non-open lots 409 etc.) leave the
  /// count hidden rather than blocking the page. 2026-12-25: a failed count
  /// read is no longer silent — it surfaces as a small inline error with
  /// Retry under the lot card (the old swallow made a broken board read look
  /// identical to "no offers").
  Future<void> _refreshOfferCounts() async {
    final openLots = _lots
        .where((l) => strOf(l, ['status'], '').toLowerCase() == 'open')
        .toList();
    var failed = false;
    for (final lot in openLots) {
      final id = strOf(lot, ['id', 'lotId']);
      try {
        final board = await ApiService.getLotOfferBoard(id);
        final analytics = board['analytics'];
        final count = analytics is Map ? (analytics['totalOffers'] as num?)?.toInt() ?? 0 : 0;
        if (mounted) setState(() => _offerCounts[id] = count);
      } catch (_) {
        failed = true;
      }
    }
    if (mounted && failed) {
      setState(() => _offerCountsError ??= _t(
          en: 'Could not load offer counts — tap to retry.',
          hi: 'ऑफर संख्या लोड नहीं हुई — पुनः प्रयास हेतु टैप करें।',
          mr: 'ऑफर संख्या लोड झाली नाही — पुन्हा प्रयत्नासाठी टॅप करा.'));
    } else if (mounted && !failed) {
      setState(() => _offerCountsError = null);
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  /// Web parity: ProduceLotsView "Post New Produce Lot" sheet.
  Future<void> _showCreateLotDialog() async {
    final lot = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const PostLotDialog(),
    );
    if (lot != null && mounted) {
      // Publish-on-post (product decision 2026-12-16). Live-verified
      // 2026-12-17: the backend now creates lots `open` already — buyers
      // can see them immediately, no extra calls needed. Only when create
      // returns any other status do we run the owner-publish fallback
      // (submit-for-review → relist; relist has no status guard — gap #22).
      // Never submit an already-`open` lot for review — that call flips it
      // back to `pending_review` and UN-publishes it (verified live).
      final newId = strOf(lot, ['id', 'lotId']);
      var published = strOf(lot, ['status']).toLowerCase() == 'open';
      String? publishError;
      if (!published && newId.isNotEmpty) {
        try {
          await ApiService.submitSellProduceLotForReview(newId);
          final updated = await ApiService.relistSellProduceLot(newId);
          published = strOf(updated, ['status']).toLowerCase() == 'open';
        } on ApiException catch (e) {
          publishError = e.message;
        } catch (_) {
          publishError = _t(
            en: 'Network error — please try again.',
            hi: 'नेटवर्क त्रुटि — कृपया पुनः प्रयास करें।',
            mr: 'नेटवर्क त्रुटी — कृपया पुन्हा प्रयत्न करा.',
          );
        }
      }
      // Server is the single source of truth — reload instead of inserting
      // locally, so a later refresh can't show the same lot twice
      // (2026-12-15 "stored twice" report; the loader also dedupes by id).
      await _loadLots();
      if (!mounted) return;
      farmerToast(
        context,
        published
            ? _t(
                en: 'Produce lot published — it is now visible to buyers in Find Produce.',
                hi: 'फसल लॉट प्रकाशित — अब यह खरीदारों को Find Produce में दिखेगा।',
                mr: 'शेतमाल लॉट प्रकाशित — आता तो खरेदीदारांना Find Produce मध्ये दिसेल.',
              )
            : publishError != null
                ? _t(
                    en: 'Could not publish the lot: $publishError — tap "Publish" on the card to retry.',
                    hi: 'लॉट प्रकाशित नहीं हो सका: $publishError — पुनः प्रयास के लिए कार्ड पर "Publish" दबाएँ।',
                    mr: 'लॉट प्रकाशित होऊ शकला नाही: $publishError — पुन्हा प्रयत्नासाठी कार्डवरील "Publish" दाबा.',
                  )
                : _t(
                    en: 'Produce lot saved — tap "Publish" on the card to make it visible to buyers.',
                    hi: 'फसल लॉट सहेजा गया — खरीदारों को दिखाने के लिए कार्ड पर "Publish" दबाएँ।',
                    mr: 'शेतमाल लॉट जतन झाला — खरेदीदारांना दाखवण्यासाठी कार्डवरील "Publish" दाबा.',
                  ),
        (published || publishError == null)
            ? const Color(0xFFC2410C)
            : Colors.red.shade700,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadLots,
      lang: widget.lang,
      title: _t(
        en: 'My Produce (माझे उत्पादन)',
        hi: 'मेरी उपज (My Produce)',
        mr: 'माझे उत्पादन (My Produce)',
      ),
      subtitle: _t(
        en: 'Connect directly with certified APMC Vyaparis & FPOs',
        hi: 'प्रमाणित व्यापारियों व एफपीओ से सीधे जुड़ें',
        mr: 'प्रमाणित व्यापारी व खरेदीदारांशी थेट जोडा व लिलाव करा',
      ),
      icon: Icons.sell_rounded,
      iconColor: const Color(0xFFC2410C),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.pickForTransport)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9FF),
                border: Border.all(color: const Color(0xFFBAE6FD)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.local_shipping_rounded, size: 15, color: Color(0xFF0369A1)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _t(
                        en: 'Pick a lot and tap “Book Transport” — the transport form opens with crop, quantity and pickup village prefilled.',
                        hi: 'एक लॉट चुनें और “Book Transport” पर टैप करें — ट्रांसपोर्ट फ़ॉर्म फसल, मात्रा और पिकअप गांव के साथ खुलता है।',
                        mr: 'एक लॉट निवडा व “Book Transport” वर टॅप करा — ट्रान्सपोर्ट फॉर्म पीक, प्रमाण व पिकअप गाव भरून उघडतो.',
                      ),
                      style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF075985)),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(_t(en: 'Exit', hi: 'बाहर', mr: 'बाहेर'),
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_lots.length} ${_t(en: 'Active Produce Lots', hi: 'सक्रिय लॉट', mr: 'सक्रिय विक्री लॉट')}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF334155),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showCreateLotDialog,
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                label: Text(_t(en: 'Sell New Lot', hi: 'नया लॉट बेचें', mr: 'नवीन लॉट नोंदवा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC2410C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: Color(0xFFC2410C)),
              ),
            )
          else if (_loadError != null && _lots.isEmpty)
            LoadErrorState(
              message: _loadError!,
              onRetry: _loadLots,
              retryLabel: _t(en: 'Retry', hi: 'पुनः प्रयास', mr: 'पुन्हा प्रयत्न'),
            )
          else if (_lots.isEmpty)
            farmerEmptyState(
              Icons.inventory_2_outlined,
              _t(en: 'No produce lots yet', hi: 'अभी कोई उत्पाद लॉट नहीं', mr: 'अजून उत्पादन लॉट नाही'),
              _t(
                en: 'Tap "Sell New Lot" to list your first produce.',
                hi: 'पहला लॉट सूचीबद्ध करने के लिए "नया लॉट बेचें" दबाएँ।',
                mr: 'पहिला लॉट नोंदवण्यासाठी "नवीन लॉट नोंदवा" दाबा.',
              ),
              const Color(0xFFC2410C),
            )
          else ...[
            ..._lots.map((lot) {
              // Server shape (GET /v1/market/lots/browse): quantityQuintal(s),
              // expectedRate / expectedPricePerQuintal, location (pickup gate),
              // photos[] — read those (with fallbacks) so every saved field
              // renders instead of "—" (2026-12-15 "data not fully shown").
              final photos = lot['photos'];
              final photoUrl = photos is List && photos.isNotEmpty
                  ? ApiService.absoluteMediaUrl(photos.first.toString())
                  : '';
              final qtyVal = lot['quantityQuintal'] ??
                  lot['quantityQuintals'] ??
                  lot['quantity'];
              final rate = lot['expectedRate'] ??
                  lot['expectedPricePerQuintal'] ??
                  lot['baseRate'];
              final rateText =
                  rate is num ? '₹${rate.round()}/q' : (rate?.toString().isNotEmpty == true ? rate.toString() : '—');
              final variety = strOf(lot, ['variety']);
              final harvest = strOf(lot, ['harvestDate']);
              final pickup = strOf(lot, ['location', 'pickupDistance']);
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x06000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (photoUrl.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          photoUrl,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            height: 150,
                            color: const Color(0xFFFFF3E0),
                            child: const Center(
                              child: Icon(Icons.image_not_supported_outlined,
                                  color: Color(0xFFC2410C), size: 32),
                            ),
                          ),
                        ),
                      ),
                    if (photoUrl.isNotEmpty) const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.inventory_2_rounded, color: Color(0xFFC2410C), size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strOf(lot, ['crop', 'cropName'], '—'),
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                '${lot['grade'] ?? '—'} • ${qtyVal is num ? (qtyVal % 1 == 0 ? qtyVal.toInt().toString() : qtyVal.toString()) : (qtyVal ?? '—')} q',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Builder(builder: (_) {
                          final badge = _lotStatusBadge(strOf(lot, ['status'], 'draft'));
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: badge.$2,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              badge.$1,
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: badge.$3,
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                    const Divider(height: 16, color: Color(0xFFF1F5F9)),
                    if (strOf(lot, ['status'], '').toLowerCase() == 'pending_review')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.hourglass_top_rounded, size: 13, color: Color(0xFFB45309)),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _t(
                                  en: 'Under review — tap Publish below to make it visible to buyers.',
                                  hi: 'समीक्षाधीन — खरीदारों को दिखाने के लिए नीचे Publish दबाएँ।',
                                  mr: 'तपासणी सुरू आहे — खरेदीदारांना दाखवण्यासाठी खालील Publish दाबा.',
                                ),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFB45309)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (strOf(lot, ['status'], '').toLowerCase() == 'pending_review')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _busyId == strOf(lot, ['id', 'lotId'])
                                ? null
                                : () => _publishLot(lot),
                            icon: const Icon(Icons.public_rounded, size: 14),
                            label: Text(_t(en: 'Publish', hi: 'प्रकाशित करें', mr: 'प्रकाशित करा')),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF15803D),
                              side: const BorderSide(color: Color(0xFFA7F3D0)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                          ),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t(en: 'Farmer Base Rate', hi: 'आधार मूल्य', mr: 'अपेक्षित मूळ भाव'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                              ),
                              Text(
                                rateText,
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _t(en: 'Vyapari Offers', hi: 'व्यापारी ऑफर', mr: 'व्यापारी ऑफर'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF15803D), fontWeight: FontWeight.bold),
                              ),
                              Text(
                                _offerCounts.containsKey(strOf(lot, ['id', 'lotId']))
                                    ? '(${_offerCounts[strOf(lot, ['id', 'lotId'])]})'
                                    : _t(en: '—', hi: '—', mr: '—'),
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF15803D),
                                ),
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // 2026-12-24: live vyapari offers on this lot — the board
                    // endpoint is owner-only and carries buyer trust summaries
                    // + Accept/Counter actions, so a placed offer updates the
                    // farmer here in real time.
                    if (strOf(lot, ['status'], '').toLowerCase() == 'open')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ElevatedButton.icon(
                            onPressed: _busyId == strOf(lot, ['id', 'lotId'])
                                ? null
                                : () => _showLotOffers(lot),
                            icon: const Icon(Icons.local_offer_rounded, size: 14),
                            label: Text(
                              _t(
                                en: 'Offers (${_offerCounts[strOf(lot, ['id', 'lotId'])] ?? '…'})',
                                hi: 'ऑफर (${_offerCounts[strOf(lot, ['id', 'lotId'])] ?? '…'})',
                                mr: 'ऑफर (${_offerCounts[strOf(lot, ['id', 'lotId'])] ?? '…'})',
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF15803D),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            [
                              if (strOf(lot, ['village']).isNotEmpty) lot['village'].toString(),
                              if (pickup.isNotEmpty) pickup,
                            ].join(' • ').isEmpty
                                ? _t(en: 'Direct Pickup', hi: 'सीधी पिकअप', mr: 'थेट पिकअप')
                                : [
                                    if (strOf(lot, ['village']).isNotEmpty) lot['village'].toString(),
                                    if (pickup.isNotEmpty) pickup,
                                  ].join(' • '),
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ),
                    if (variety.isNotEmpty || harvest.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.eco_outlined, size: 14, color: Color(0xFF64748B)),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              [
                                if (variety.isNotEmpty) '${_t(en: 'Variety', hi: 'किस्म', mr: 'वाण')}: $variety',
                                if (harvest.isNotEmpty) '${_t(en: 'Harvest', hi: 'कटाई', mr: 'तोडणी')}: $harvest',
                              ].join(' • '),
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (['draft', 'rejected'].contains(strOf(lot, ['status'], 'draft').toLowerCase()))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: _busyId == strOf(lot, ['id', 'lotId'])
                              ? null
                              : () => _submitLotForReview(lot),
                          icon: const Icon(Icons.verified_rounded, size: 14),
                          label: Text(_t(en: 'Submit Review', hi: 'समीक्षा हेतु भेजें', mr: 'तपासणीस पाठवा')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB45309),
                            side: const BorderSide(color: Color(0xFFFCD34D)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                          ),
                        ),
                      ),
                    if (['draft', 'rejected'].contains(strOf(lot, ['status'], 'draft').toLowerCase()))
                      const SizedBox(height: 6),
                    if (strOf(lot, ['status'], '').toLowerCase() == 'taken_down')
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: _busyId == strOf(lot, ['id', 'lotId'])
                              ? null
                              : () => _relistLot(lot),
                          icon: const Icon(Icons.replay_rounded, size: 14),
                          label: Text(_t(en: 'Relist', hi: 'पुनः सूचीबद्ध करें', mr: 'पुन्हा सूचीबद्ध करा')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFC2410C),
                            side: const BorderSide(color: Color(0xFFFDBA74)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                          ),
                        ),
                      ),
                    if (strOf(lot, ['status'], '').toLowerCase() == 'taken_down')
                      const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: widget.pickForTransport
                          ? ElevatedButton.icon(
                              onPressed: () => _bookTransportForLot(lot),
                              icon: const Icon(Icons.local_shipping_rounded, size: 14),
                              label: Text(_t(en: 'Book Transport', hi: 'ट्रांसपोर्ट बुक करें', mr: 'ट्रान्सपोर्ट बुक करा')),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                              ),
                            )
                          : OutlinedButton.icon(
                              onPressed: () => _bookTransportForLot(lot),
                              icon: const Icon(Icons.local_shipping_outlined, size: 14),
                              label: Text(_t(en: 'Book Transport', hi: 'ट्रांसपोर्ट बुक करें', mr: 'ट्रान्सपोर्ट बुक करा')),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF059669),
                                side: const BorderSide(color: Color(0xFFA7F3D0)),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                              ),
                            ),
                    ),
                    const SizedBox(height: 6),
                    // 2026-12-26 (user request): remove/delete a listed lot —
                    // DELETE /v1/market/lots/{id} (own lots only server-side).
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _busyId == strOf(lot, ['id', 'lotId']) ? null : () => _deleteLot(lot),
                        icon: Icon(Icons.delete_outline_rounded, size: 14, color: Colors.red.shade600),
                        label: Text(_t(en: 'Delete lot', hi: 'लॉट हटाएं', mr: 'लॉट हटवा'),
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.red.shade600)),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30)),
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (_offerCountsError != null)
              GestureDetector(
                onTap: () {
                  setState(() => _offerCountsError = null);
                  _refreshOfferCounts();
                },
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDA4AF)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded, size: 14, color: Colors.red.shade700),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(_offerCountsError!,
                            style: GoogleFonts.inter(fontSize: 10.5, color: Colors.red.shade700)),
                      ),
                      Icon(Icons.refresh_rounded, size: 14, color: Colors.red.shade700),
                    ],
                  ),
                ),
              ),
          ],

          const SizedBox(height: 16),
          _buyerLeadsSection(),
        ],
      ),
    );
  }

  /// Web `goBookTransport(lot)` — /farmer/transport?open=lot&sourceLotId=…
  void _bookTransportForLot(Map<String, dynamic> lot) {
    final qty = numOf(lot, ['quantityQuintal', 'quantityQuintals', 'quantity']);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookVehiclePage(
          lang: widget.lang,
          sourceLot: {
            'id': strOf(lot, ['id', '_id']),
            'crop': strOf(lot, ['crop', 'cropName']),
            'qty': ?qty,
            'pickup': strOf(lot, ['village', 'location']),
          },
        ),
      ),
    );
  }

  /// Lot lifecycle badge (web ProduceLotsView parity) — buyers only see
  /// "open" lots; drafts must be submitted for review + approved.
  (String, Color, Color) _lotStatusBadge(String raw) {
    final s = raw.toLowerCase();
    if (s == 'open' || s == 'active' || s == 'live') {
      return (
        _t(en: 'Open', hi: 'खुला', mr: 'खुले'),
        const Color(0xFFDCFCE7),
        const Color(0xFF15803D),
      );
    }
    if (s == 'pending_review' || s == 'in_review' || s == 'pending') {
      return (
        _t(en: 'In review', hi: 'समीक्षा में', mr: 'तपासणीत'),
        const Color(0xFFFEF3C7),
        const Color(0xFFB45309),
      );
    }
    if (s == 'rejected') {
      return (
        _t(en: 'Rejected', hi: 'अस्वीकृत', mr: 'नाकारले'),
        const Color(0xFFFEE2E2),
        const Color(0xFFB91C1C),
      );
    }
    if (s == 'sold') {
      return (
        _t(en: 'Sold', hi: 'बिका', mr: 'विकले'),
        const Color(0xFFE0F2FE),
        const Color(0xFF0369A1),
      );
    }
    if (s == 'taken_down' || s == 'taken down') {
      return (
        _t(en: 'Taken down', hi: 'हटाया गया', mr: 'काढून टाकले'),
        const Color(0xFFFEE2E2),
        const Color(0xFF991B1B),
      );
    }
    if (s == 'draft' || s.isEmpty) {
      return (
        _t(en: 'Draft', hi: 'मसौदा', mr: 'मसुदा'),
        const Color(0xFFF1F5F9),
        const Color(0xFF64748B),
      );
    }
    return (raw, const Color(0xFFF1F5F9), const Color(0xFF64748B));
  }

  Future<void> _submitLotForReview(Map<String, dynamic> lot) async {
    final id = strOf(lot, ['id', 'lotId']);
    if (id.isEmpty) return;
    setState(() => _busyId = id);
    try {
      await ApiService.submitSellProduceLotForReview(id);
      if (!mounted) return;
      farmerToast(
        context,
        _t(
          en: 'Lot sent for review — buyers see it once approved.',
          hi: 'लॉट समीक्षा के लिए भेजा गया — अनुमोदन के बाद खरीदार देख सकेंगे।',
          mr: 'लॉट तपासणीस पाठवला — मंजुरीनंतर खरेदीदार पाहू शकतील.',
        ),
        const Color(0xFFC2410C),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      farmerToast(context, e.message, Colors.red.shade700);
    } catch (_) {
      if (!mounted) return;
      farmerToast(
        context,
        _t(en: 'Could not submit for review — please try again.', hi: 'समीक्षा के लिए नहीं भेजा जा सका — फिर प्रयास करें।', mr: 'तपासणीस पाठवता आले नाही — पुन्हा प्रयत्न करा.'),
        Colors.red.shade700,
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
    await _loadLots();
  }

  /// 2026-12-24: the lot's live offer board (owner-only endpoint) — best
  /// rate first with buyer trust summaries. Accept / Counter act on the
  /// offer server-side; Chat opens the negotiation thread that was created
  /// with the offer (room id = offer id).
  void _showLotOffers(Map<String, dynamic> lot) {
    final lotId = strOf(lot, ['id', 'lotId']);
    final crop = strOf(lot, ['crop'], _t(en: 'Produce', hi: 'उपज', mr: 'उत्पादन'));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetCtx) => _LotOffersSheet(
        lotId: lotId,
        crop: crop,
        lang: widget.lang,
        onChanged: () {
          _refreshOfferCounts();
          _loadLots();
        },
      ),
    );
  }

  /// Publish a pending_review lot (owner-only relist — no admin step; the
  /// product decision is that farmer posts go straight to buyers, with the
  /// admin monitoring/editing/deleting afterwards).
  Future<void> _publishLot(Map<String, dynamic> lot) async {
    final id = strOf(lot, ['id', 'lotId']);
    if (id.isEmpty) return;
    setState(() => _busyId = id);
    try {
      final updated = await ApiService.relistSellProduceLot(id);
      if (!mounted) return;
      final ok = strOf(updated, ['status'], '').toLowerCase() == 'open';
      farmerToast(
        context,
        ok
            ? _t(
                en: 'Lot published — visible to buyers in Find Produce now.',
                hi: 'लॉट प्रकाशित — अब खरीदारों को Find Produce में दिख रहा है।',
                mr: 'लॉट प्रकाशित — आता खरेदीदारांना Find Produce मध्ये दिसत आहे.',
              )
            : _t(
                en: 'Lot updated — server status: ${strOf(updated, ['status'], 'unknown')}.',
                hi: 'लॉट अपडेट हुआ — सर्वर स्थिति: ${strOf(updated, ['status'], 'unknown')}.',
                mr: 'लॉट अपडेट झाला — सर्वर स्थिती: ${strOf(updated, ['status'], 'unknown')}.',
              ),
        ok ? const Color(0xFFC2410C) : Colors.red.shade700,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      farmerToast(context, e.message, Colors.red.shade700);
    } catch (_) {
      if (!mounted) return;
      farmerToast(
        context,
        _t(en: 'Could not publish — please try again.', hi: 'प्रकाशित नहीं हो सका — फिर प्रयास करें।', mr: 'प्रकाशित होऊ शकले नाही — पुन्हा प्रयत्न करा.'),
        Colors.red.shade700,
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
    await _loadLots();
  }

  /// Relist a taken-down lot (owner-only recovery — `taken_down` is
  /// terminal for admin moderation; the server picks the new status).
  Future<void> _deleteLot(Map<String, dynamic> lot) async {
    final id = strOf(lot, ['id', 'lotId']);
    if (id.isEmpty) return;
    final crop = strOf(lot, ['crop'], trLang(widget.lang, 'this lot', 'यह लॉट', 'हा लॉट'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trLang(widget.lang, 'Delete lot?', 'लॉट हटाएं?', 'लॉट हटवायचा?'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text(
          trLang(
            widget.lang,
            '"$crop" will be permanently removed from the marketplace. Buyers will no longer see it.',
            '"$crop" मंडी से हमेशा के लिए हटा दिया जाएगा। खरीदार अब इसे नहीं देख सकेंगे।',
            '"$crop" कायमचे काढून टाकला जाईल. खरेदीदार आता हे पाहू शकणार नाहीत.',
          ),
          style: GoogleFonts.inter(fontSize: 12),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Back', 'वापस', 'मागे'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = id);
    try {
      await ApiService.deleteProduceLot(id);
      if (!mounted) return;
      farmerToast(
        context,
        _t(en: 'Lot deleted.', hi: 'लॉट हटा दिया गया।', mr: 'लॉट हटवला.'),
        const Color(0xFF15803D),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
    await _loadLots();
  }

  Future<void> _relistLot(Map<String, dynamic> lot) async {
    final id = strOf(lot, ['id', 'lotId']);
    if (id.isEmpty) return;
    setState(() => _busyId = id);
    try {
      final updated = await ApiService.relistSellProduceLot(id);
      if (!mounted) return;
      final newStatus = strOf(updated, ['status'], '');
      farmerToast(
        context,
        _t(
          en: 'Lot relisted${newStatus.isNotEmpty ? ' (now $newStatus)' : ''} — buyers see it once it is open.',
          hi: 'लॉट पुनः सूचीबद्ध हुआ${newStatus.isNotEmpty ? ' (अब $newStatus)' : ''} — खुला होने पर खरीदार देख सकेंगे।',
          mr: 'लॉट पुन्हा सूचीबद्ध झाला${newStatus.isNotEmpty ? ' (आता $newStatus)' : ''} — खुले की खरेदीदार पाहू शकतील.',
        ),
        const Color(0xFFC2410C),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      farmerToast(context, e.message, Colors.red.shade700);
    } catch (_) {
      if (!mounted) return;
      farmerToast(
        context,
        _t(en: 'Could not relist — please try again.', hi: 'पुनः सूचीबद्ध नहीं हो सका — फिर प्रयास करें।', mr: 'पुन्हा सूचीबद्ध होऊ शकले नाही — पुन्हा प्रयत्न करा.'),
        Colors.red.shade700,
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
    await _loadLots();
  }

  // ------------------------------ Buyer Leads ------------------------------
  // Web ProduceLotsView "Buyer Leads" — received leads with source=lot.

  String _leadStatusLabel(String s) => switch (s) {
        'submitted' || 'new' => _t(en: 'Submitted', hi: 'सबमिट किया', mr: 'सबमिट केले'),
        'contacted' => _t(en: 'In contact', hi: 'संपर्क में', mr: 'संपर्कात'),
        'dealDone' || 'sold' => _t(en: 'Deal completed', hi: 'सौदा पूरा', mr: 'करार पूर्ण'),
        'dismissed' => _t(en: 'Did not happen', hi: 'हुआ नहीं', mr: 'झाले नाही'),
        'withdrawn' => _t(en: 'Withdrawn', hi: 'वापस लिया', mr: 'मागे घेतले'),
        'rejected' => _t(en: 'Rejected', hi: 'अस्वीकृत', mr: 'नाकारलेले'),
        _ => s,
      };

  Widget _buyerLeadsSection() {
    final filters = <(String, String)>[
      ('all', _t(en: 'All', hi: 'सभी', mr: 'सर्व')),
      ('submitted', _t(en: 'submitted', hi: 'सबमिट', mr: 'सबमिट')),
      ('contacted', _t(en: 'contacted', hi: 'संपर्क में', mr: 'संपर्कात')),
      ('dealDone', _t(en: 'dealDone', hi: 'सौदा पूरा', mr: 'करार पूर्ण')),
      ('withdrawn', _t(en: 'withdrawn', hi: 'वापस लिया', mr: 'मागे घेतले')),
      ('dismissed', _t(en: 'dismissed', hi: 'खारिज', mr: 'काढून टाकले')),
    ];
    final visible = _leadFilter == 'all'
        ? _buyerLeads
        : _buyerLeads
            .where((l) => strOf(l, ['status']) == _leadFilter ||
                (_leadFilter == 'submitted' && strOf(l, ['status']) == 'new'))
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${_t(en: 'Buyer Leads', hi: 'खरीदार लीड', mr: 'खरेदीदार लीड')} (${_buyerLeads.length})',
          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
        ),
        const SizedBox(height: 3),
        Text(
          _t(
            en: 'Buyers who tapped "Contact Farmer" on your lots. Call, WhatsApp or chat with them and close the deal directly — then mark it sold.',
            hi: 'आपके लॉट पर "किसान से संपर्क करें" दबाने वाले खरीदार। उनसे कॉल, WhatsApp या चैट करें और सीधा सौदा करें — फिर बिका हुआ चिह्नित करें।',
            mr: 'तुमच्या लॉटवर "शेतकऱ्याशी संपर्क करा" दाबलेले खरेदीदार. त्यांच्याशी कॉल, WhatsApp किंवा चॅट करा व थेट करार करा — मग विकले असे नोंदवा.',
          ),
          style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: filters
              .map((f) => GestureDetector(
                    onTap: () => setState(() => _leadFilter = f.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: _leadFilter == f.$1 ? const Color(0xFFC2410C) : Colors.white,
                        border: Border.all(
                            color: _leadFilter == f.$1 ? const Color(0xFFC2410C) : const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        f.$2,
                        style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: _leadFilter == f.$1 ? Colors.white : const Color(0xFF64748B)),
                      ),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          farmerEmptyState(
            Icons.people_outline_rounded,
            _leadFilter == 'all'
                ? _t(
                    en: 'No buyer leads yet. They will appear here when buyers contact you about your lots.',
                    hi: 'अभी कोई खरीदार लीड नहीं। खरीदार संपर्क करने पर यहां दिखेंगे।',
                    mr: 'अजून खरेदीदार लीड नाहीत. खरेदीदार संपर्क केल्यावर येथे दिसतील.',
                  )
                : _t(
                    en: 'No $_leadFilter leads right now.',
                    hi: 'अभी कोई $_leadFilter लीड नहीं।',
                    mr: 'सध्या $_leadFilter लीड नाहीत.',
                  ),
            '',
            const Color(0xFFC2410C),
          )
        else
          ...visible.map(_buyerLeadCard),
      ],
    );
  }

  Widget _buyerLeadCard(Map<String, dynamic> lead) {
    final id = strOf(lead, ['id', '_id']);
    final buyer = lead['buyerContact'] is Map
        ? Map<String, dynamic>.from(lead['buyerContact'] as Map)
        : <String, dynamic>{};
    final name = strOf(buyer, ['fullName', 'name'], _t(en: 'Buyer', hi: 'खरीदार', mr: 'खरेदीदार'));
    final status = strOf(lead, ['status'], 'submitted');
    final crop = strOf(lead, ['lotCrop'], _t(en: 'Produce', hi: 'उत्पाद', mr: 'उत्पादन'));
    final expected = lead['expectedRate'] ?? lead['pricePerUnit'];
    final phone = strOf(buyer, ['phoneDigits', 'phone']);
    final wa = strOf(buyer, ['whatsappDigits', 'whatsapp']);
    final roomId = strOf(lead, ['chatRoomId']);

    return farmerCard(
      borderColor: const Color(0xFFFED7AA),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(name,
                  style: GoogleFonts.inter(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              if (buyer['verified'] == true)
                farmerStatusChip(_t(en: 'Verified Vyapari', hi: 'सत्यापित व्यापारी', mr: 'सत्यापित व्यापारी'),
                    const Color(0xFF0369A1)),
              farmerStatusChip(_leadStatusLabel(status),
                  status == 'dealDone' || status == 'sold' ? const Color(0xFF0369A1) : const Color(0xFFB45309)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${_t(en: 'Interested in', hi: 'रुचि', mr: 'रुची')}: $crop'
            '${expected is num ? ' · ${_t(en: 'expected', hi: 'अपेक्षित', mr: 'अपेक्षित')} ₹$expected/q' : ''}',
            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569)),
          ),
          if (lead['finalRate'] is num) ...[
            const SizedBox(height: 3),
            Text(
              '${_t(en: 'Closed at', hi: 'बंद हुआ', mr: 'बंद झाला')} ₹${lead['finalRate']}/q',
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF15803D)),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (phone.isNotEmpty)
                _leadAction(Icons.call_rounded, _t(en: 'Call buyer', hi: 'खरीदार को कॉल', mr: 'खरेदीदाराला कॉल'),
                    () => _launch('tel:+$phone')),
              if (wa.isNotEmpty)
                _leadAction(Icons.chat_rounded, _t(en: 'WhatsApp buyer', hi: 'WhatsApp करें', mr: 'WhatsApp करा'),
                    () => _launch('https://wa.me/$wa')),
              if (roomId.isNotEmpty)
                _leadAction(Icons.forum_outlined, _t(en: 'Chat with buyer', hi: 'चैट करें', mr: 'चॅट करा'),
                    () => farmerToast(
                        context,
                        _t(
                          en: 'In-app chat is coming soon — open this conversation on the Agrovercity website for now.',
                          hi: 'इन-ऐप चैट जल्द आ रही है — अभी यह बातचीत Agrovercity वेबसाइट पर खोलें।',
                          mr: 'इन-ॲप चॅट लवकरच येत आहे — सध्या हा संवाद Agrovercity वेबसाइटवर उघडा.',
                        ),
                        const Color(0xFF0369A1))),
              if (status == 'submitted' || status == 'new')
                _leadAction(Icons.check_rounded, _t(en: 'Mark Contacted', hi: 'संपर्क चिह्नित करें', mr: 'संपर्क नोंदवा'),
                    () => _setLeadStatus(lead, 'contacted')),
              if (status != 'dealDone' && status != 'sold' && status != 'dismissed')
                _leadAction(Icons.sell_rounded, _t(en: 'Mark Sold', hi: 'बिका चिह्नित करें', mr: 'विकले नोंदवा'),
                    () => _openLeadSold(lead), busy: _busyId == id),
              if (status == 'dealDone' || status == 'sold')
                // 2026-12-25: two-way reputation — the farmer rates the buyer
                // after the deal closes (lot_sale); the vyapari rates the
                // farmer from their deal card (lot_purchase).
                _leadAction(Icons.star_rounded, _t(en: 'Rate buyer', hi: 'खरीदार को रेट करें', mr: 'खरेदीदाराला रेट द्या'),
                    () => _rateBuyer(lead), busy: _busyId == id),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _rateBuyer(Map<String, dynamic> lead) async {
    final id = strOf(lead, ['id', '_id']);
    final buyer = lead['buyerContact'] is Map
        ? strOf(Map<String, dynamic>.from(lead['buyerContact'] as Map), ['fullName', 'name'],
            _t(en: 'the buyer', hi: 'खरीदार', mr: 'खरेदीदार'))
        : _t(en: 'the buyer', hi: 'खरीदार', mr: 'खरेदीदार');
    setState(() => _busyId = id);
    try {
      final done = await showRatingDialog(
        context,
        lang: widget.lang,
        title: _t(en: 'Rate the buyer', hi: 'खरीदार को रेट करें', mr: 'खरेदीदाराला रेट द्या'),
        subtitle: _t(
          en: 'How was the deal with $buyer? One rating per deal.',
          hi: '$buyer के साथ सौदा कैसा रहा? प्रति सौदा एक रेटिंग।',
          mr: '$buyer सोबतचा करार कसा होता? प्रति करार एक रेटिंग.',
        ),
        onSubmit: (stars, comment) => ApiService.submitRating(
          bookingKind: 'lot_sale',
          bookingId: id,
          stars: stars,
          comment: comment,
          targetRole: null,
        ),
      );
      if (done && mounted) {
        farmerToast(
          context,
          _t(en: 'Thanks! Your rating was recorded.', hi: 'धन्यवाद! आपकी रेटिंग दर्ज हो गई।', mr: 'धन्यवाद! तुमची रेटिंग नोंदवली गेली.'),
          const Color(0xFFC2410C),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget _leadAction(IconData icon, String label, VoidCallback onTap, {bool busy = false}) {
    return OutlinedButton.icon(
      onPressed: busy ? null : onTap,
      icon: Icon(icon, size: 13),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF334155),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    );
  }

  Future<void> _launch(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _setLeadStatus(Map<String, dynamic> lead, String status, {int? finalRate}) async {
    final id = strOf(lead, ['id', '_id']);
    setState(() => _busyId = id);
    final ok = await ApiService.updateLeadStatus(id, status, finalRate: finalRate);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (status == 'dealDone') {
      final buyer = lead['buyerContact'] is Map
          ? strOf(Map<String, dynamic>.from(lead['buyerContact'] as Map), ['name', 'fullName'], 'buyer')
          : 'buyer';
      farmerToast(
        context,
        ok
            ? _t(
                en: 'Deal with $buyer recorded — lot marked sold.',
                hi: '$buyer के साथ सौदा दर्ज — लॉट बिका हुआ चिह्नित।',
                mr: '$buyer सोबतचा करार नोंदवला — लॉट विकला.',
              )
            : _t(en: 'Could not update — please try again.', hi: 'अपडेट नहीं हुआ — फिर प्रयास करें।', mr: 'अपडेट झाले नाही — पुन्हा प्रयत्न करा.'),
        ok ? const Color(0xFFC2410C) : Colors.red.shade700,
      );
    }
    await _loadLots();
  }

  /// Web "Mark Sold" lead modal — Final rate + "Confirm — Lot Sold" →
  /// PATCH /v1/leads/{id} {status: dealDone, finalRate} (server marks the lot sold).
  void _openLeadSold(Map<String, dynamic> lead) {
    final prefill = lead['finalRate'] ?? lead['expectedRate'] ?? lead['pricePerUnit'];
    final rateCtrl = TextEditingController(text: prefill is num && prefill > 0 ? '${prefill.round()}' : '');
    var busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(_t(en: 'Mark Sold', hi: 'बिका चिह्नित करें', mr: 'विकले नोंदवा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${_t(en: 'Lot', hi: 'लॉट', mr: 'लॉट')}: ${strOf(lead, ['lotCrop'], '—')}'
                '${lead['quantityQuintals'] is num ? ' · ${_t(en: 'Quantity', hi: 'मात्रा', mr: 'प्रमाण')}: ${lead['quantityQuintals']} q' : ''}',
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF475569)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(_t(
                  en: 'Final rate you closed at (₹/q, optional)',
                  hi: 'अंतिम दर (₹/q, वैकल्पिक)',
                  mr: 'अंतिम दर (₹/q, ऐच्छिक)',
                )),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_t(en: 'Cancel', hi: 'रद्द', mr: 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC2410C), foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      final rate = int.tryParse(rateCtrl.text);
                      Navigator.pop(ctx);
                      await _setLeadStatus(lead, 'dealDone',
                          finalRate: rate != null && rate > 0 ? rate : null);
                    },
              child: Text(_t(en: 'Confirm — Lot Sold', hi: 'पक्का — लॉट बिका', mr: 'नक्की — लॉट विकला')),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// POST NEW PRODUCE LOT (web ProduceLotsView parity)
// ==========================================

/// Web QUALITY GRADES verbatim.
const _kGrades = [
  ('A', 'Grade A (Export/Premium)'),
  ('B', 'Grade B (Standard)'),
  ('C', 'Grade C (Commercial)'),
  ('Ungraded', 'Ungraded (Field run)'),
];

class PostLotDialog extends StatefulWidget {
  const PostLotDialog({super.key});

  @override
  State<PostLotDialog> createState() => _PostLotDialogState();
}

class _PostLotDialogState extends State<PostLotDialog> {
  static const _accent = Color(0xFFC2410C);

  final _cropCtrl = TextEditingController();
  final _varietyCtrl = TextEditingController();
  // Empty by default (2026-12-15) — the farmer types what they sell; no
  // demo quantity/price gets submitted accidentally.
  final _qtyCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _villageCtrl = TextEditingController();
  final _pickupCtrl = TextEditingController();

  String _grade = 'A';
  DateTime? _harvestDate;

  List<String> _catalog = [];
  List<String> _matches = [];
  bool _showMatches = false;

  Uint8List? _photoBytes;
  String _photoUrl = '';
  bool _photoBusy = false;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Web loads the full crop catalog once and filters client-side.
    ApiService.cropSuggest('', limit: 100).then((items) {
      if (!mounted) return;
      setState(() {
        _catalog = items
            .map((e) => (e['name'] ?? '').toString())
            .where((e) => e.isNotEmpty)
            .toList();
      });
    });
  }

  @override
  void dispose() {
    _cropCtrl.dispose();
    _varietyCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _villageCtrl.dispose();
    _pickupCtrl.dispose();
    super.dispose();
  }

  void _onCropChanged(String q) {
    final needle = q.trim().toLowerCase();
    setState(() {
      _showMatches = needle.isNotEmpty;
      _matches = needle.isEmpty
          ? []
          : _catalog.where((c) => c.toLowerCase().contains(needle)).take(6).toList();
    });
  }

  Future<void> _pickHarvestDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _harvestDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null) setState(() => _harvestDate = picked);
  }

  String get _harvestIso =>
      _harvestDate == null ? '' : _harvestDate!.toIso8601String().substring(0, 10);

  String get _harvestLabel {
    if (_harvestDate == null) return 'Pick date';
    final d = _harvestDate!;
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  Future<void> _pickPhoto() async {
    try {
      // 2026-12-19: both options — system camera (field shot) or gallery.
      final x = await pickImageWithSource(context);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoBusy = true;
        _error = null;
      });
      final url = await ApiService.uploadAvatarImage(
        bytes: bytes,
        filename: x.name.isNotEmpty ? x.name : 'lot-photo.jpg',
      );
      if (!mounted) return;
      setState(() {
        _photoUrl = url;
        _photoBusy = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _photoBusy = false;
          _error = 'Photo upload failed — you can still post without a photo.';
        });
      }
    }
  }

  Future<void> _submit() async {
    final crop = _cropCtrl.text.trim();
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (crop.isEmpty) {
      setState(() => _error = 'Crop is required — type to search crops.');
      return;
    }
    if (qty <= 0) {
      setState(() => _error = 'Enter a quantity above zero (quintals).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final lot = await ApiService.createSellProduceLot({
        'crop': crop,
        if (_varietyCtrl.text.trim().isNotEmpty) 'variety': _varietyCtrl.text.trim(),
        'quantityQuintal': qty,
        'grade': _grade,
        'expectedPricePerQuintal': price,
        if (_pickupCtrl.text.trim().isNotEmpty) 'location': _pickupCtrl.text.trim(),
        if (_villageCtrl.text.trim().isNotEmpty) 'village': _villageCtrl.text.trim(),
        if (_harvestIso.isNotEmpty) 'harvestDate': _harvestIso,
        if (_photoUrl.isNotEmpty) 'photos': [_photoUrl],
        'submitForReview': false,
      });
      if (mounted) Navigator.pop(context, lot);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message.toUpperCase().contains('KYC')
            ? 'Complete your identity verification (KYC) to post produce — your lot was not published.'
            : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not post the produce lot — please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Post New Produce Lot',
            style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            'List your harvested crop — buyers contact you directly as soon as you post',
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 14, color: Color(0xFFDC2626)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(_error!, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF991B1B))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _cropCtrl,
                onChanged: _onCropChanged,
                decoration: farmerInputDeco(
                  'Crop',
                  icon: Icons.grass_rounded,
                ).copyWith(hintText: 'Type to search crops — e.g. Onion, Soybean, कांदा'),
              ),
              if (_showMatches && _matches.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: _matches.map((c) {
                      return InkWell(
                        onTap: () => setState(() {
                          _cropCtrl.text = c;
                          _showMatches = false;
                        }),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Text(c, style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF334155))),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _varietyCtrl,
                decoration: farmerInputDeco('Variety', icon: Icons.eco_rounded)
                    .copyWith(hintText: 'e.g. JS 335, Nashik Red'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco('Quantity (q)', icon: Icons.scale_rounded, hint: 'e.g. 20'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _grade,
                      isDense: true,
                      isExpanded: true,
                      decoration: farmerInputDeco('Quality Grade'),
                      items: _kGrades
                          .map((g) => DropdownMenuItem(
                                value: g.$1,
                                child: Text(g.$2, style: GoogleFonts.inter(fontSize: 10.5), overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _grade = v ?? 'A'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco('Expected Price (₹/q)', icon: Icons.currency_rupee_rounded, hint: 'e.g. 3850'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: _pickHarvestDate,
                      borderRadius: BorderRadius.circular(10),
                      child: InputDecorator(
                        decoration: farmerInputDeco('Harvest Date', icon: Icons.calendar_month_rounded),
                        child: Text(
                          _harvestLabel,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: _harvestDate == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _villageCtrl,
                decoration: farmerInputDeco('Village / Taluka', icon: Icons.location_on_outlined)
                    .copyWith(hintText: 'e.g. Khed, Niphad'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pickupCtrl,
                decoration: farmerInputDeco('Pickup Location / Gate', icon: Icons.warehouse_rounded),
              ),
              const SizedBox(height: 10),
              Text('Produce Photo', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
              const SizedBox(height: 6),
              if (_photoBytes != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(_photoBytes!, height: 110, width: double.infinity, fit: BoxFit.cover),
                ),
              if (_photoBytes != null) const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _photoBusy ? null : _pickPhoto,
                icon: _photoBusy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.upload_rounded, size: 16),
                label: Text(
                  _photoBusy ? 'Uploading…' : (_photoUrl.isNotEmpty ? 'Change Photo' : 'Upload Photo'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: const BorderSide(color: _accent),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'A real photo of your produce gets the most buyer leads.',
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _submit,
          icon: _saving
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.campaign_rounded, size: 16),
          label: Text(
            _saving ? 'Posting…' : 'Post Produce Lot',
            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
  }
}

// ==========================================================================
// Lot offer board sheet (2026-12-24) — farmer-side view of the live vyapari
// offers on one lot. Data: GET /v1/market/lots/{id}/offers (owner-only,
// best-rate first, per-buyer trust summary + board analytics). Actions:
// Accept / Counter (POST /v1/offers/{id}/{accept|counter}) and Chat (the
// negotiation thread created with the offer — room id = offer id).
// ==========================================================================

class _LotOffersSheet extends StatefulWidget {
  final String lotId;
  final String crop;
  final String lang;
  final VoidCallback onChanged;

  const _LotOffersSheet({
    required this.lotId,
    required this.crop,
    required this.lang,
    required this.onChanged,
  });

  @override
  State<_LotOffersSheet> createState() => _LotOffersSheetState();
}

class _LotOffersSheetState extends State<_LotOffersSheet> {
  static const Color _accent = Color(0xFF15803D);

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _offers = [];
  Map<String, dynamic> _analytics = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final board = await ApiService.getLotOfferBoard(widget.lotId);
      if (!mounted) return;
      setState(() {
        final data = board['data'];
        _offers = data is List
            ? data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : [];
        final analytics = board['analytics'];
        _analytics = analytics is Map ? Map<String, dynamic>.from(analytics) : {};
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message; // verbatim server error (e.g. owner-only 403)
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = trLang(widget.lang, 'Could not load offers — please try again.',
            'ऑफर लोड नहीं हो सके — पुनः प्रयास करें।', 'ऑफर लोड झाले नाहीत — पुन्हा प्रयत्न करा.');
      });
    }
  }

  Future<void> _act(Map<String, dynamic> offer, String action, {num? counterPrice}) async {
    final id = strOf(offer, ['id', 'offerId']);
    try {
      final res = await ApiService.offerAction(id, action, counterPrice: counterPrice);
      if (!mounted) return;
      Navigator.of(context).pop();
      farmerToast(
        context,
        trLang(
          widget.lang,
          action == 'accept'
              ? 'Offer accepted — deal confirmed with ${strOf(offer, ['fromName'], trLang(widget.lang, 'the buyer', 'खरीदार', 'खरेदीदार'))}.'
              : action == 'counter'
                  ? 'Counter offer sent.'
                  : 'Offer declined.',
          action == 'accept'
              ? 'ऑफर स्वीकारा — ${strOf(offer, ['fromName'], 'खरीदार')} के साथ सौदा पक्का।'
              : action == 'counter'
                  ? 'काउंटर ऑफर भेजा गया।'
                  : 'ऑफर अस्वीकार किया गया।',
          action == 'accept'
              ? 'ऑफर मान्य — ${strOf(offer, ['fromName'], 'खरेदीदार')} सोबत दिल निश्चित.'
              : action == 'counter'
                  ? 'काउंटर ऑफर पाठवला.'
                  : 'ऑफर नाकारला.',
        ),
        _accent,
      );
      // A locked deal moves the conversation to the purchase room — the
      // offer room itself is read-only from here (server: CHAT_CLOSED).
      if (action == 'accept') {
        await _openDealRoom(res, strOf(offer, ['fromName'], trLang(widget.lang, 'Buyer', 'खरीदार', 'खरेदीदार')));
      }
      widget.onChanged();
    } on ApiException catch (e) {
      if (!mounted) return;
      farmerToast(context, e.message, Colors.red.shade700);
    }
  }

  /// After both parties agree, the server creates the purchase (deal) with
  /// its own chat room. Open it so the farmer never types into the dead
  /// offer room ("this thread is closed — read-only").
  Future<void> _openDealRoom(Map<String, dynamic> actionRes, String counterpartyName) async {
    final purchase = actionRes['purchase'];
    final purchaseId = purchase is Map ? strOf(Map<String, dynamic>.from(purchase), ['id']) : '';
    if (purchaseId.isEmpty) return;
    try {
      final room = await ApiService.openPurchaseChat(purchaseId, persona: 'farmer');
      if (!mounted) return;
      final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (roomId.isEmpty) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: roomId,
            title: counterpartyName,
            subtitle: trLang(widget.lang, 'Deal chat', 'सौदा चैट', 'करार चॅट'),
            lang: widget.lang,
            accent: _accent,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    }
  }

  Future<void> _showCounterDialog(Map<String, dynamic> offer) async {
    final current = numOf(offer, ['pricePerUnit']) ?? 0;
    final ctrl = TextEditingController(text: current > 0 ? current.toStringAsFixed(0) : '');
    final countered = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          trLang(widget.lang, 'Counter offer (₹/${strOf(offer, ['unit'], 'quintal')})', 'काउंटर ऑफर (₹/${strOf(offer, ['unit'], 'क्विंटल')})', 'काउंटर ऑफर (₹/${strOf(offer, ['unit'], 'क्विंटल')})'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: farmerInputDeco(
            trLang(widget.lang, 'Your rate', 'आपका भाव', 'तुमचा भाव'),
            icon: Icons.currency_rupee_rounded,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(trLang(widget.lang, 'Send', 'भेजें', 'पाठवा')),
          ),
        ],
      ),
    );
    if (countered == null || countered.isEmpty) return;
    final price = num.tryParse(countered);
    if (price == null || price <= 0) return;
    await _act(offer, 'counter', counterPrice: price);
  }

  @override
  Widget build(BuildContext context) {
    final total = _offers.length;
    final best = numOf(_analytics, ['bestRate']);
    final avg = numOf(_analytics, ['avgRate']);
    final expected = numOf(_analytics, ['rateVsExpected', 'expected']);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                trLang(widget.lang, 'Offers on ${widget.crop} ($total)', '${widget.crop} पर ऑफर ($total)', '${widget.crop} वरील ऑफर ($total)'),
                style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
              ),
              if (best != null && best > 0) ...[
                const SizedBox(height: 6),
                Text(
                  trLang(
                    widget.lang,
                    'Best ₹$best${avg != null && avg > 0 ? ' · avg ₹${avg.toStringAsFixed(avg % 1 == 0 ? 0 : 2)}' : ''}${expected != null && expected > 0 ? ' · your rate ₹$expected' : ''}',
                    'सर्वोत्तम ₹$best${avg != null && avg > 0 ? ' · औसत ₹${avg.toStringAsFixed(avg % 1 == 0 ? 0 : 2)}' : ''}${expected != null && expected > 0 ? ' · आपका भाव ₹$expected' : ''}',
                    'सर्वोत्तम ₹$best${avg != null && avg > 0 ? ' · सरासरी ₹${avg.toStringAsFixed(avg % 1 == 0 ? 0 : 2)}' : ''}${expected != null && expected > 0 ? ' · तुमचा भाव ₹$expected' : ''}',
                  ),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
              ],
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator(color: _accent)),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                      TextButton(onPressed: _load, child: Text(trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'))),
                    ],
                  ),
                )
              else if (_offers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      trLang(widget.lang, 'No offers yet — shared with vyaparis in Find Produce.', 'अभी कोई ऑफर नहीं — Find Produce में व्यापारियों को दिख रहा है।', 'अजून ऑफर नाहीत — Find Produce मध्ये व्यापाऱ्यांना दिसत आहे.'),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
                    ),
                  ),
                )
              else
                for (final o in _offers) _offerCard(o),
            ],
          ),
        ),
      ),
    );
  }

  Widget _offerCard(Map<String, dynamic> o) {
    final name = strOf(o, ['fromName'], trLang(widget.lang, 'Vyapari', 'व्यापारी', 'व्यापारी'));
    final price = numOf(o, ['pricePerUnit']);
    final qty = numOf(o, ['quantity']);
    final unit = strOf(o, ['unit'], 'quintal');
    final status = strOf(o, ['status'], 'pending');
    final buyer = o['buyer'] is Map ? Map<String, dynamic>.from(o['buyer'] as Map) : const <String, dynamic>{};
    final verified = buyer['verified'] == true;
    final counter = o['counter'] is Map ? Map<String, dynamic>.from(o['counter'] as Map) : null;
    final id = strOf(o, ['id', 'offerId']);
    final pending = status == 'pending';
    // 'pending' and 'countered' are the server's negotiable statuses — the
    // chat stays open for both; accepted/rejected/withdrawn/expired are
    // terminal (the negotiation thread is read-only server-side).
    final negotiable = pending || status == 'countered';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: const Color(0xFFDCFCE7),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'V',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: _accent),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(name,
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        if (verified) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.verified_rounded, size: 14, color: Color(0xFF0284C7)),
                        ],
                      ],
                    ),
                    Text(
                      [
                        if (strOf(buyer, ['district']).isNotEmpty) strOf(buyer, ['district']),
                        if ((buyer['completedPurchases'] as num?) != null)
                          '${buyer['completedPurchases']} ${trLang(widget.lang, 'deals', 'सौदे', 'उत्पादने')}',
                      ].join(' · '),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              farmerStatusChip(
                status == 'accepted'
                    ? trLang(widget.lang, 'ACCEPTED', 'स्वीकृत', 'मान्य')
                    : status == 'rejected'
                        ? trLang(widget.lang, 'DECLINED', 'अस्वीकृत', 'नाकारले')
                        : status == 'withdrawn'
                            ? trLang(widget.lang, 'WITHDRAWN', 'वापस', 'मागे')
                            : status == 'countered'
                                ? trLang(widget.lang, 'COUNTERED', 'काउंटर', 'काउंटर')
                                : status == 'expired'
                                    ? trLang(widget.lang, 'EXPIRED', 'समाप्त', 'कालबाह्य')
                                    : trLang(widget.lang, 'PENDING', 'लंबित', 'प्रलंबित'),
                status == 'accepted'
                    ? const Color(0xFF15803D)
                    : status == 'pending'
                        ? const Color(0xFFB45309)
                        : status == 'countered'
                            ? const Color(0xFF7C3AED)
                            : const Color(0xFF64748B),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            trLang(
              widget.lang,
              '₹${price ?? '—'}/$unit · ${qty ?? '—'} $unit',
              '₹${price ?? '—'}/$unit · ${qty ?? '—'} $unit',
              '₹${price ?? '—'}/$unit · ${qty ?? '—'} $unit',
            ),
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: _accent),
          ),
          if (counter != null && numOf(counter, ['pricePerUnit']) != null) ...[
            const SizedBox(height: 3),
            Text(
              trLang(widget.lang, 'You countered ₹${numOf(counter, ['pricePerUnit'])}/$unit',
                  'आपने काउंटर किया ₹${numOf(counter, ['pricePerUnit'])}/$unit', 'तुम्ही काउंटर केले ₹${numOf(counter, ['pricePerUnit'])}/$unit'),
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF7C3AED)),
            ),
          ],
          if (strOf(o, ['message']).isNotEmpty) ...[
            const SizedBox(height: 3),
            Text('“${strOf(o, ['message'])}”',
                style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF475569))),
          ],
          if (negotiable) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (pending) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _act(o, 'accept'),
                      icon: const Icon(Icons.check_rounded, size: 14),
                      label: Text(trLang(widget.lang, 'Accept', 'स्वीकारें', 'मान्य करा')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showCounterDialog(o),
                      icon: const Icon(Icons.handshake_rounded, size: 14),
                      label: Text(trLang(widget.lang, 'Counter', 'काउंटर', 'काउंटर')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF7C3AED),
                        side: BorderSide(color: Colors.purple.withValues(alpha: 0.4)),
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                IconButton(
                  tooltip: trLang(widget.lang, 'Chat with buyer', 'खरीदार से चैट', 'खरेदीदाराशी चॅट'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ChatThreadPage(roomId: id, title: name, lang: widget.lang, accent: _accent),
                    ));
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: _accent),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
