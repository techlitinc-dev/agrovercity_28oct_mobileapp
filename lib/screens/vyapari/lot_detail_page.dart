// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Lot Detail
// Web parity: lot detail view — lot summary, live offers, Place Offer
// (POST /v1/offers {targetType:'lot', targetId, pricePerUnit, quantity}),
// counter / withdraw on my own offers. API V5-V9.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class LotDetailPage extends StatefulWidget {
  final String lotId;
  final String lang;
  const LotDetailPage({super.key, required this.lotId, this.lang = 'en'});

  @override
  State<LotDetailPage> createState() => _LotDetailPageState();
}

class _LotDetailPageState extends State<LotDetailPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  Map<String, dynamic> _lot = {};
  List<Map<String, dynamic>> _offers = [];
  // 2026-12-25: verbatim /v1/offers/mine failure — shown with a Retry tap
  // instead of masquerading as "no offers" (the old catch→[] swallow).
  String? _offersError;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    // 2026-12-25: the offers read is intentionally independent of the lot
    // read — getMyOffers now THROWS on failure (the old swallow made a
    // broken /v1/offers/mine look like "no offers"), and a failed offers
    // read must not blank the whole lot detail.
    final lot = await ApiService.getMarketLot(widget.lotId);
    List<Map<String, dynamic>> mine = [];
    String? offersError;
    try {
      final sent = await ApiService.getMyOffers(filter: 'sent', targetType: 'lot');
      mine = sent.where((o) => strOf(o, ['targetId']) == widget.lotId).toList();
    } on ApiException catch (e) {
      offersError = e.message;
    }
    if (!mounted) return;
    setState(() {
      _lot = lot;
      _offers = mine;
      _offersError = offersError;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final crop = strOf(_lot, ['crop', 'commodity', 'title'], '—');
    final qty = numOf(_lot, ['quantityQuintals', 'quantityQuintal', 'quantity']);
    final reserve = numOf(_lot, ['reservePricePerUnit', 'reservePrice', 'pricePerUnit',
        'expectedPricePerQuintal', 'expectedRate']);
    final farmer = strOf(_lot, ['farmerName', 'farmer', 'ownerName']);
    final village = strOf(_lot, ['village', 'pickupVillage', 'location']);
    // Farmer lot photos (2026-12-15) — buyers see the produce image(s).
    final photos = _lot['photos'];
    final photoUrls = photos is List
        ? photos.map((e) => ApiService.absoluteMediaUrl(e.toString())).toList()
        : <String>[];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(crop),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (photoUrls.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.network(
                              photoUrls.first,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                height: 180,
                                color: const Color(0xFFFFF3E0),
                                child: const Center(
                                  child: Icon(Icons.image_not_supported_outlined,
                                      color: _accent, size: 32),
                                ),
                              ),
                            ),
                          ),
                        if (photoUrls.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              trLang(widget.lang, '+${photoUrls.length - 1} more photo(s)',
                                  '+${photoUrls.length - 1} और फोटो', '+${photoUrls.length - 1} आणखी फोटो'),
                              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                            ),
                          ),
                        if (photoUrls.isNotEmpty) const SizedBox(height: 10),
                        farmerCard(
                          borderColor: _accent.withValues(alpha: 0.25),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _kv(trLang(widget.lang, 'Commodity', 'माल', 'माल'), crop),
                              if (qty != null)
                                _kv(trLang(widget.lang, 'Quantity', 'मात्रा', 'प्रमाण'),
                                    '${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} q'),
                              if (reserve != null)
                                _kv(trLang(widget.lang, 'Reserve price', 'रिजर्व भाव', 'रिझर्व भाव'), '₹${reserve.round()}/q'),
                              if (farmer.isNotEmpty)
                                _kv(trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी'), farmer),
                              if (village.isNotEmpty)
                                _kv(trLang(widget.lang, 'Pickup', 'पिकअप', 'पिकअप'), village),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Text(
                                trLang(widget.lang, 'My offers (${_offers.length})', 'मेरे ऑफर (${_offers.length})',
                                    'माझे ऑफर (${_offers.length})'),
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                              const Spacer(),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _accent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                ),
                                onPressed: _busyId != null ? null : _showPlaceOffer,
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: Text(
                                  trLang(widget.lang, 'Place Offer', 'ऑफर करें', 'ऑफर करा'),
                                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_offersError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GestureDetector(
                              onTap: _load,
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                                      child: Text(_offersError!,
                                          style: GoogleFonts.inter(fontSize: 10.5, color: Colors.red.shade700)),
                                    ),
                                    Icon(Icons.refresh_rounded, size: 14, color: Colors.red.shade700),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else if (_offers.isEmpty)
                          farmerEmptyState(
                            Icons.local_offer_outlined,
                            trLang(widget.lang, 'You have not offered on this lot yet', 'आपने इस लॉट पर अभी ऑफर नहीं किया',
                                'तुम्ही या लॉटवर अजून ऑफर केलेला नाही'),
                            trLang(
                              widget.lang,
                              'Tap Place Offer — the farmer sees it instantly on their lot. Other buyers\' bids stay hidden from everyone but the farmer (mandi privacy).',
                              'Place Offer दबाएं — किसान को तुरंत दिखेगा। दूसरे खरीदारों की बोलियाँ सिर्फ किसान को दिखती हैं।',
                              'Place Offer दाबा — शेतकऱ्याला लगेच दिसेल. इतर खरेदीदारांच्या बोल्या फक्त शेतकऱ्यालाच दिसतात.',
                            ),
                            _accent,
                          )
                        else
                          for (final o in _offers) _buildOfferCard(o),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(String title) {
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
                child: const Icon(Icons.spa_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      widget.lotId.toUpperCase(),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(k, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
          ),
          Expanded(
            child: Text(v,
                style: GoogleFonts.inter(
                    fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
          ),
        ],
      ),
    );
  }

  Widget _buildOfferCard(Map<String, dynamic> o) {
    final id = strOf(o, ['id', 'offerId']);
    final price = numOf(o, ['pricePerUnit', 'amount']);
    final qty = numOf(o, ['quantity']);
    final unit = strOf(o, ['unit'], 'q');
    final status = strOf(o, ['status'], 'pending').toLowerCase();
    final mine = true; // this page lists only MY offers (offers/mine sent)
    final counter = o['counter'] is Map ? Map<String, dynamic>.from(o['counter'] as Map) : null;
    final counterPrice = numOf(counter ?? const {}, ['pricePerUnit']);
    final accepted = status == 'accepted';

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.local_offer_rounded, color: _accent, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '₹${(price ?? 0).round()}/$unit${qty != null ? ' · ${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} $unit' : ''}',
                  style: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                ),
                if (counterPrice != null)
                  Text(
                    trLang(widget.lang, 'Farmer countered: ₹${counterPrice.round()}/$unit — tap Withdraw and place a new offer to accept it.',
                        'किसान का काउंटर: ₹${counterPrice.round()}/$unit — मानने के लिए Withdraw दबाकर नया ऑफर करें।',
                        'शेतकऱ्याचे काउंटर: ₹${counterPrice.round()}/$unit — मान्यतेसाठी Withdraw दाबून नवीन ऑफर करा.'),
                    style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF7C3AED)),
                  )
                else
                  Text(
                    '${trLang(widget.lang, 'you', 'आप', 'तुम्ही')} · ${trLang(
                      widget.lang,
                      accepted
                          ? 'ACCEPTED by the farmer — deal confirmed'
                          : status == 'pending'
                              ? 'pending with the farmer'
                              : status == 'rejected'
                                  ? 'declined by the farmer'
                                  : status == 'expired'
                                      ? 'expired (offers close 24 h after placing)'
                                      : status == 'countered'
                                          ? 'the farmer countered — see above'
                                          : status,
                      accepted
                          ? 'किसान ने स्वीकारा — सौदा पक्का'
                          : status == 'pending'
                              ? 'किसान के पास लंबित'
                              : status == 'rejected'
                                  ? 'किसान ने अस्वीकार किया'
                                  : status == 'expired'
                                      ? 'समाप्त (ऑफर देने के 24 घंटे बाद बंद)'
                                      : status == 'countered'
                                          ? 'किसान का काउंटर — ऊपर देखें'
                                          : status,
                      accepted
                          ? 'शेतकऱ्याने मान्य केले — दिल निश्चित'
                          : status == 'pending'
                              ? 'शेतकऱ्याकडे प्रलंबित'
                              : status == 'rejected'
                                  ? 'शेतकऱ्याने नाकारले'
                                  : status == 'expired'
                                      ? 'कालबाह्य (ऑफर दिल्यापासून 24 तासांनी बंद)'
                                      : status == 'countered'
                                          ? 'शेतकऱ्याचे काउंटर — वर पहा'
                                          : status,
                    )}',
                    style: GoogleFonts.inter(fontSize: 10.5, color: accepted ? const Color(0xFF15803D) : const Color(0xFF64748B)),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (mine && status != 'withdrawn' && !accepted)
            TextButton(
              onPressed: _busyId == id
                  ? null
                  : () => _act(id, () => ApiService.offerAction(id, 'withdraw'),
                      trLang(widget.lang, 'Offer withdrawn.', 'ऑफर वापस लिया।', 'ऑफर मागे घेतला.')),
              child: Text(
                trLang(widget.lang, 'Withdraw', 'वापस लें', 'मागे घ्या'),
                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.red.shade600),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _act(String id, Future<void> Function() call, String successMsg) async {
    setState(() => _busyId = id);
    try {
      await call();
      if (mounted) farmerToast(context, successMsg, _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showPlaceOffer() {
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Place offer', 'ऑफर करें', 'ऑफर करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Price per quintal (₹)', 'प्रति क्विंटल भाव (₹)', 'प्रति क्विंटल भाव (₹)'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Quantity (q)', 'मात्रा (क्विं.)', 'प्रमाण (क्विं.)'),
                  icon: Icons.scale_rounded,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: msgCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Message (optional)', 'संदेश (वैकल्पिक)', 'संदेश (ऐच्छिक)'),
                  hint: trLang(widget.lang, 'Pickup arranged, cash terms…', 'पिकअप तय, नकदी शर्तें…', 'पिकअप तयार, रोख अटी…'),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      final price = num.tryParse(priceCtrl.text.trim());
                      final qty = num.tryParse(qtyCtrl.text.trim());
                      if (price == null || price <= 0 || qty == null || qty <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter a valid price and quantity.',
                            'मान्य भाव व मात्रा दर्ज करें।', 'वैध भाव व प्रमाण टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        // Server contract: pricePerUnit is an INTEGER field —
                        // send a whole number (1450.5 would 422).
                        final priceInt = price.round();
                        if ((price - priceInt).abs() > 0.001) {
                          setDlg(() => error = trLang(
                              widget.lang, 'Enter a whole-rupee rate (e.g. 1450).',
                              'पूरे रुपये का भाव दर्ज करें (जैसे 1450)।', 'पूर्ण रुपयांचा भाव टाका (उदा. 1450).'));
                          return;
                        }
                        final payload = <String, dynamic>{
                          'targetType': 'lot',
                          'targetId': widget.lotId,
                          'pricePerUnit': priceInt,
                          'quantity': qty,
                        };
                        if (msgCtrl.text.trim().isNotEmpty) payload['message'] = msgCtrl.text.trim();
                        await ApiService.placeOffer(payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Offer placed.', 'ऑफर दर्ज हुआ।', 'ऑफर नोंदला.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Place offer', 'ऑफर करें', 'ऑफर करा')),
            ),
          ],
        ),
      ),
    );
  }
}
