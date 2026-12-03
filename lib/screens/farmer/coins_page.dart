// ==========================================================================
// FARMER PAGE (docs/02 extras) — Kisan Coins
// Web parity: /farmer/coins (Coins & Rewards — gamification wallet)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

class CoinsPage extends StatefulWidget {
  final String lang;
  const CoinsPage({super.key, this.lang = 'en'});

  @override
  State<CoinsPage> createState() => _CoinsPageState();
}

class _CoinsPageState extends State<CoinsPage> {
  static const Color _accent = Color(0xFFA16207);

  bool _loading = true;
  Map<String, dynamic> _status = {};
  List<Map<String, dynamic>> _ledger = [];
  List<Map<String, dynamic>> _rewards = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getKisanCoinsData(),
      ApiService.getKisanCoinsLedger(),
      ApiService.getKisanCoinRewards(),
    ]);
    if (!mounted) return;
    setState(() {
      _status = results[0] as Map<String, dynamic>;
      _ledger = results[1] as List<Map<String, dynamic>>;
      _rewards = results[2] as List<Map<String, dynamic>>;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final coins = _status['agriCoins'] ?? 0;
    final title = strOf(_status, ['title'], '');
    final tier = strOf(_status, ['tier'], '');
    final streak = _status['dailyStreak'] ?? 0;
    final progress = (_status['progressPct'] as num?)?.toDouble() ?? 0.0;

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Kisan Coins (किसान कॉइन्स)', 'किसान कॉइन्स', 'किसान कॉईन्स'),
      subtitle: trLang(
        widget.lang,
        'Earn coins on farm activity & redeem rewards',
        'कृषि गतिविधि पर कॉइन्स कमाएं और पुरस्कार पाएं',
        'शेती कृतींवर कॉईन्स कमवा व बक्षिसे मिळवा',
      ),
      icon: Icons.stars_rounded,
      iconColor: _accent,
      child: _loading
          ? const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator(color: _accent)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Wallet card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFB45309)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.stars_rounded, color: Colors.white, size: 28),
                          const SizedBox(width: 10),
                          Text(
                            '$coins',
                            style: GoogleFonts.inter(fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            trLang(widget.lang, 'AgriCoins', 'एग्रीकॉइन्स', 'अग्रीकॉईन्स'),
                            style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withValues(alpha: 0.9)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (title.isNotEmpty)
                        Text(
                          '$title${tier.isNotEmpty ? ' • ${tier.toUpperCase()}' : ''}',
                          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (progress / 100).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: Colors.white.withValues(alpha: 0.3),
                          valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${trLang(widget.lang, 'Daily streak', 'दैनिक स्ट्रीक', 'दैनिक स्ट्रीक')}: $streak ${trLang(widget.lang, 'days', 'दिन', 'दिवस')}',
                        style: GoogleFonts.inter(fontSize: 11, color: Colors.white.withValues(alpha: 0.9)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Rewards catalog
                if (_rewards.isNotEmpty) ...[
                  Text(
                    trLang(widget.lang, 'Redeem Rewards', 'पुरस्कार पाएं', 'बक्षिसे मिळवा'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                  ),
                  const SizedBox(height: 8),
                  ..._rewards.take(6).map((r) {
                    return farmerCard(
                      borderColor: const Color(0xFFFDE68A),
                      child: Row(
                        children: [
                          const Icon(Icons.redeem_rounded, color: _accent, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strOf(r, ['title', 'name'], 'Reward'),
                                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                                ),
                                if (strOf(r, ['description']).isNotEmpty)
                                  Text(
                                    strOf(r, ['description']),
                                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                          farmerStatusChip('${r['coinsCost'] ?? r['coins'] ?? r['costCoins'] ?? '?'} coins', _accent),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                ],

                // Ledger
                Text(
                  trLang(widget.lang, 'Coin History', 'कॉइन इतिहास', 'कॉईन इतिहास'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                if (_ledger.isEmpty)
                  farmerEmptyState(
                    Icons.receipt_long_rounded,
                    trLang(widget.lang, 'No coin activity yet', 'अभी कोई कॉइन गतिविधि नहीं', 'अजून कॉईन व्यवहार नाही'),
                    trLang(
                      widget.lang,
                      'Earn coins by logging diary entries, scans and referrals.',
                      'डायरी, स्कैन और रेफरल से कॉइन्स कमाएं।',
                      'डायरी, स्कॅन व रेफरलने कॉईन्स कमवा.',
                    ),
                    _accent,
                  )
                else
                  ..._ledger.map((e) {
                    final amount = numOf(e, ['amount', 'coins', 'delta']) ?? 0;
                    final positive = amount >= 0;
                    return farmerCard(
                      borderColor: const Color(0xFFFDE68A),
                      child: Row(
                        children: [
                          Icon(
                            positive ? Icons.add_circle_rounded : Icons.remove_circle_rounded,
                            color: positive ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strOf(e, ['reason', 'description', 'type'], trLang(widget.lang, 'Coin transaction', 'कॉइन लेनदेन', 'कॉईन व्यवहार')),
                                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A)),
                                ),
                                Text(
                                  strOf(e, ['createdAt', 'date', 'timestamp']),
                                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${positive ? '+' : ''}$amount',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: positive ? const Color(0xFF15803D) : const Color(0xFFB91C1C),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
