// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Agri Market: Wishlist
// Web parity: /mall/wishlist (WishlistView.tsx) — saved products with
// Move to Cart / Remove; "Your wishlist is empty" verbatim empty state.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MallWishlistPage extends StatefulWidget {
  final String lang;
  const MallWishlistPage({super.key, this.lang = 'en'});

  @override
  State<MallWishlistPage> createState() => _MallWishlistPageState();
}

class _MallWishlistPageState extends State<MallWishlistPage> {
  static const Color _accent = Color(0xFF1E7B44);

  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getMallWishlist();
    if (!mounted) return;
    setState(() {
      _items = rows;
      _loading = false;
    });
  }

  Future<void> _moveToCart(Map<String, dynamic> p) async {
    final id = strOf(p, ['id', 'productId', '_id']);
    setState(() => _busyId = id);
    final ok = await ApiService.addToCart(id);
    if (ok) await ApiService.removeFromWishlist(id);
    if (!mounted) return;
    setState(() => _busyId = null);
    farmerToast(
      context,
      ok
          ? trLang(widget.lang, 'Moved to cart.', 'कार्ट में ले जाया गया।', 'कार्टमध्ये हलवले.')
          : trLang(widget.lang, 'Could not move to cart — please try again.', 'कार्ट में नहीं ले जा सके — फिर प्रयास करें।', 'कार्टमध्ये हलवता आले नाही — पुन्हा प्रयत्न करा.'),
      ok ? _accent : Colors.red.shade700,
    );
    await _load();
  }

  Future<void> _remove(Map<String, dynamic> p) async {
    final id = strOf(p, ['id', 'productId', '_id']);
    setState(() => _busyId = id);
    final ok = await ApiService.removeFromWishlist(id);
    if (!mounted) return;
    setState(() => _busyId = null);
    farmerToast(
      context,
      ok
          ? trLang(widget.lang, 'Removed from wishlist.', 'विशलिस्ट से हटाया गया।', 'विशलिस्टमधून हटवले.')
          : trLang(widget.lang, 'Could not remove — please try again.', 'हटाया नहीं गया — फिर प्रयास करें।', 'हटवता आले नाही — पुन्हा प्रयत्न करा.'),
      ok ? _accent : Colors.red.shade700,
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'My Wishlist', 'मेरी विशलिस्ट', 'माझी विशलिस्ट'),
      subtitle: trLang(
        widget.lang,
        'Products you saved from the Agri Market',
        'Agri Market से सहेजे गए प्रोडक्ट',
        'Agri Market वरून जतन केलेले प्रोडक्ट',
      ),
      icon: Icons.favorite_rounded,
      iconColor: const Color(0xFFE11D48),
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : _items.isEmpty
              ? farmerEmptyState(
                  Icons.favorite_outline_rounded,
                  trLang(widget.lang, 'Your wishlist is empty', 'आपकी विशलिस्ट खाली है', 'तुमची विशलिस्ट रिकामी आहे'),
                  trLang(
                    widget.lang,
                    'Tap the heart on any product to save it here.',
                    'किसी भी प्रोडक्ट पर दिल दबाकर यहां सहेजें।',
                    'कोणत्याही प्रोडक्टवरील हृदय दाबून येथे जतन करा.',
                  ),
                  _accent,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _items.map((p) {
                    final id = strOf(p, ['id', 'productId', '_id']);
                    final price = p['price'] ?? p['priceRupees'] ?? p['mrp'];
                    return farmerCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(strOf(p, ['name', 'title'], trLang(widget.lang, 'Product', 'प्रोडक्ट', 'प्रोडक्ट')),
                                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                                Text(
                                  [
                                    if (price is num) '₹${price.round()}',
                                    strOf(p, ['category', 'brand']),
                                  ].where((e) => e.isNotEmpty).join(' · '),
                                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: _busyId == id ? null : () => _moveToCart(p),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            ),
                            child: Text(trLang(widget.lang, 'Move to Cart', 'कार्ट में ले जाएं', 'कार्टमध्ये हलवा')),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            onPressed: _busyId == id ? null : () => _remove(p),
                            tooltip: trLang(widget.lang, 'Remove from wishlist', 'विशलिस्ट से हटाएं', 'विशलिस्टमधून हटवा'),
                            icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Color(0xFFE11D48)),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
    );
  }
}
