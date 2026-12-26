// ==========================================================================
// VYAPARI PAGE (docs/07) — My Offers / माझे ऑफर (2026-12-24 user request)
// Every offer the vyapari has placed (GET /v1/offers/mine?filter=sent), with
// live status — pending / farmer countered ₹X / accepted / withdrawn —
// the lot name, and a tap through to the lot. The server notification flow
// already deep-links /dashboard/p/myOffers; this is the page it promised.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';
import 'lot_detail_page.dart';

class VyapariMyOffersPage extends StatefulWidget {
  final String lang;
  const VyapariMyOffersPage({super.key, this.lang = 'en'});

  @override
  State<VyapariMyOffersPage> createState() => _VyapariMyOffersPageState();
}

class _VyapariMyOffersPageState extends State<VyapariMyOffersPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  List<Map<String, dynamic>> _offers = [];
  // targetId → crop name (lazy-loaded per distinct lot for display).
  final Map<String, String> _lotCrops = {};
  String? _error;
  String? _busyId;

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
      final offers = await ApiService.getMyOffers(filter: 'sent');
      if (!mounted) return;
      setState(() {
        _offers = offers;
        _loading = false;
      });
      _loadLotNames(offers);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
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

  Future<void> _loadLotNames(List<Map<String, dynamic>> offers) async {
    final ids = offers
        .map((o) => strOf(o, ['targetId']))
        .where((id) => id.isNotEmpty && !_lotCrops.containsKey(id))
        .toSet();
    for (final id in ids) {
      try {
        final lot = await ApiService.getMarketLot(id);
        if (!mounted) return;
        final crop = strOf(lot, ['crop', 'commodity', 'title'], id);
        setState(() => _lotCrops[id] = crop);
      } catch (_) {
        if (mounted) setState(() => _lotCrops[id] = id);
      }
    }
  }

  /// Accept the farmer's counter (POST /v1/offers/{id}/accept). When both
  /// parties agreed the response carries `purchase` — route straight into
  /// the deal room (the offer room goes read-only once accepted).
  Future<void> _acceptCounter(Map<String, dynamic> offer) async {
    final id = strOf(offer, ['id', 'offerId']);
    setState(() => _busyId = id);
    try {
      final res = await ApiService.offerAction(id, 'accept');
      if (!mounted) return;
      farmerToast(
        context,
        trLang(widget.lang, 'Counter accepted — deal confirmed.', 'काउंटर स्वीकारा — सौदा पक्का।', 'काउंटर मान्य — करार निश्चित.'),
        const Color(0xFF15803D),
      );
      final purchase = res['purchase'];
      final purchaseId = purchase is Map ? strOf(Map<String, dynamic>.from(purchase), ['id']) : '';
      if (purchaseId.isNotEmpty) {
        try {
          final room = await ApiService.openPurchaseChat(purchaseId, persona: 'seller');
          if (!mounted) return;
          final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
          if (roomId.isNotEmpty) {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatThreadPage(
                  roomId: roomId,
                  title: strOf(offer, ['toName'], trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी')),
                  subtitle: trLang(widget.lang, 'Deal chat', 'सौदा चैट', 'करार चॅट'),
                  lang: widget.lang,
                  accent: _accent,
                ),
              ),
            );
          }
        } on ApiException catch (e) {
          if (mounted) farmerToast(context, e.message, Colors.red.shade700);
        }
      }
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _withdraw(Map<String, dynamic> offer) async {
    final id = strOf(offer, ['id', 'offerId']);
    setState(() => _busyId = id);
    try {
      await ApiService.offerAction(id, 'withdraw');
      if (!mounted) return;
      farmerToast(context,
          trLang(widget.lang, 'Offer withdrawn.', 'ऑफर वापस लिया।', 'ऑफर मागे घेतला.'), _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF7C4A03), Color(0xFFB45309), Color(0xFFF57C00)],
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
                      child: const Icon(Icons.local_offer_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trLang(widget.lang, 'My Offers', 'मेरे ऑफर', 'माझे ऑफर'),
                            style: GoogleFonts.inter(
                                fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                          Text(
                            trLang(widget.lang, 'Your bids & the farmer\'s response',
                                'आपकी बोलियाँ व किसान का जवाब', 'तुमच्या बोल्या व शेतकऱ्याचे उत्तर'),
                            style: GoogleFonts.inter(
                                fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_loading)
                const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: Center(child: CircularProgressIndicator(color: _accent)),
                )
              else if (_error != null) ...[
                const SizedBox(height: 40),
                Center(
                  child: Column(
                    children: [
                      Text(_error!, style: GoogleFonts.inter(fontSize: 12, color: Colors.red.shade700)),
                      TextButton(onPressed: _load, child: Text(trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'))),
                    ],
                  ),
                ),
              ] else if (_offers.isEmpty)
                farmerEmptyState(
                  Icons.local_offer_outlined,
                  trLang(widget.lang, 'No offers placed yet', 'अभी कोई ऑफर नहीं किया', 'अजून कोणता ऑफर केलेला नाही'),
                  trLang(
                    widget.lang,
                    'Open Find Produce, tap a lot and use Place Offer — your bids land here with the farmer\'s response.',
                    'Find Produce खोलें, लॉट पर Place Offer करें — आपकी बोलियाँ किसान के जवाब के साथ यहाँ आएंगी।',
                    'Find Produce उघडा, लॉटवर Place Offer करा — तुमच्या बोल्या शेतकऱ्याच्या उत्तरासह येथे येतील.',
                  ),
                  _accent,
                )
              else ...[
                const SizedBox(height: 6),
                for (final o in _offers) _offerCard(o),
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

  Widget _offerCard(Map<String, dynamic> o) {
    final id = strOf(o, ['id', 'offerId']);
    final targetId = strOf(o, ['targetId']);
    final isLot = strOf(o, ['targetType']) == 'lot';
    final crop = _lotCrops[targetId] ?? (isLot ? targetId : trLang(widget.lang, 'Requirement', 'मांग', 'मागणी'));
    final price = numOf(o, ['pricePerUnit']);
    final qty = numOf(o, ['quantity']);
    final unit = strOf(o, ['unit'], 'quintal');
    final status = strOf(o, ['status'], 'pending').toLowerCase();
    final counter = o['counter'] is Map ? Map<String, dynamic>.from(o['counter'] as Map) : null;
    final counterPrice = numOf(counter ?? const {}, ['pricePerUnit']);
    final accepted = status == 'accepted';
    final pending = status == 'pending';

    final statusText = accepted
        ? trLang(widget.lang, 'ACCEPTED by farmer', 'किसान ने स्वीकारा', 'शेतकऱ्याने मान्य केले')
        : status == 'withdrawn'
            ? trLang(widget.lang, 'WITHDRAWN', 'वापस लिया', 'मागे घेतला')
            : status == 'rejected'
                ? trLang(widget.lang, 'DECLINED by farmer', 'किसान ने अस्वीकारा', 'शेतकऱ्याने नाकारले')
                : status == 'expired'
                    ? trLang(widget.lang, 'EXPIRED (offers close 24 h after placing)', 'समाप्त (ऑफर देने के 24 घंटे बाद बंद)', 'कालबाह्य (ऑफर दिल्यापासून 24 तासांनी बंद)')
                    : counterPrice != null
                        ? trLang(widget.lang, 'Farmer countered ₹${counterPrice.round()}/$unit', 'किसान का काउंटर ₹${counterPrice.round()}/$unit', 'शेतकऱ्याचे काउंटर ₹${counterPrice.round()}/$unit')
                        : trLang(widget.lang, 'PENDING with farmer', 'किसान के पास लंबित', 'शेतकऱ्याकडे प्रलंबित');
    final statusColor = accepted
        ? const Color(0xFF15803D)
        : pending
            ? (counterPrice != null ? const Color(0xFF7C3AED) : const Color(0xFFB45309))
            : status == 'expired'
                ? const Color(0xFF64748B)
                : const Color(0xFF64748B);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: isLot && targetId.isNotEmpty
            ? () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => LotDetailPage(lotId: targetId, lang: widget.lang)))
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.local_offer_rounded, color: _accent, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    crop,
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '₹${(price ?? 0).round()}/$unit${qty != null ? ' · ${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} $unit' : ''}',
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: _accent),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    statusText,
                    style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: statusColor),
                    maxLines: 2,
                  ),
                ],
              ),
            ),
            if (pending && counterPrice != null)
              TextButton(
                onPressed: _busyId == id ? null : () => _acceptCounter(o),
                child: Text(
                  trLang(widget.lang, 'Accept ₹${counterPrice.round()}', '₹${counterPrice.round()} स्वीकारें', '₹${counterPrice.round()} मान्य'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF15803D)),
                ),
              ),
            if (pending)
              TextButton(
                onPressed: _busyId == id ? null : () => _withdraw(o),
                child: Text(
                  trLang(widget.lang, 'Withdraw', 'वापस लें', 'मागे घ्या'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.red.shade600),
                ),
              )
            else
              const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF94A3B8)),
                  ],
                ),
              ),
            );
  }
}
