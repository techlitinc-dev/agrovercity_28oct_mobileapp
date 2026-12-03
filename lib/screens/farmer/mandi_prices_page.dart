// ==========================================================================
// FARMER PAGE (docs/02) — converted from modal sheet to dedicated page
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

class MandiPricesPage extends StatefulWidget {
  final String lang;
  const MandiPricesPage({super.key, this.lang = 'en'});

  @override
  State<MandiPricesPage> createState() => _MandiPricesPageState();
}

class _MandiPricesPageState extends State<MandiPricesPage> {
  bool _isLoading = false;
  bool _isRefreshing = false;
  String _selectedCommodity = 'All';
  List<Map<String, dynamic>> _mandiData = [];
  Map<String, dynamic>? _mandiMeta;

  // My Alerts tab — web parity (/farmer/mandi "My Alerts" watchlist)
  int _tab = 0;
  List<Map<String, dynamic>> _watchlist = [];

  @override
  void initState() {
    super.initState();
    _loadMandi();
    _loadWatchlist();
  }

  Future<void> _loadWatchlist() async {
    final items = await ApiService.getMandiWatchlist();
    if (mounted) setState(() => _watchlist = items);
  }

  Future<void> _addWatch(String commodity) async {
    final ok = await ApiService.addMandiWatch(commodity);
    if (mounted) {
      farmerToast(
        context,
        ok
            ? _t(en: '$commodity added to My Alerts', hi: '$commodity अलर्ट में जोड़ा गया', mr: '$commodity अलर्टमध्ये जोडले')
            : _t(en: 'Could not add alert', hi: 'अलर्ट नहीं जोड़ सके', mr: 'अलर्ट जोडू शकलो नाही'),
        ok ? const Color(0xFFA16207) : Colors.red.shade700,
      );
      if (ok) _loadWatchlist();
    }
  }

  Future<void> _loadMandi({String? commodity}) async {
    if (_mandiData.isEmpty) {
      setState(() => _isLoading = true);
    }
    final selected = commodity ?? _selectedCommodity;
    final commodityParam =
        (selected == 'All' || selected == 'सर्व') ? null : selected;
    final meta = await ApiService.getLiveMandiDataWithMeta(
      district: 'Nashik',
      commodity: commodityParam,
    );
    if (mounted) {
      setState(() {
        _mandiMeta = meta;
        final list = meta['data'];
        if (list is List<Map<String, dynamic>>) {
          _mandiData = list;
        } else if (list is List) {
          _mandiData = List<Map<String, dynamic>>.from(list);
        }
        _isLoading = false;
        _isRefreshing = false;
      });
    }
  }

  Future<void> _refreshMandiLive() async {
    setState(() => _isRefreshing = true);
    final meta = await ApiService.refreshLiveMandiData(district: 'Nashik');
    if (mounted) {
      setState(() {
        _mandiMeta = meta;
        final list = meta['data'];
        if (list is List<Map<String, dynamic>>) {
          _mandiData = list;
        } else if (list is List) {
          _mandiData = List<Map<String, dynamic>>.from(list);
        }
        _isRefreshing = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    final reportedDate = _mandiMeta?['reportedDate'] ?? '2026-10-30';
    final sourceName = _mandiMeta?['source'] ?? 'Open Government Data Platform India';

    final commodityFilters = [
      {'id': 'All', 'label': _t(en: 'All', hi: 'सभी', mr: 'सर्व')},
      {'id': 'Onion', 'label': _t(en: 'Onion', hi: 'प्याज', mr: 'कांदा')},
      {'id': 'Pomegranate', 'label': _t(en: 'Pomegranate', hi: 'अनार', mr: 'डाळिंब')},
      {'id': 'Tomato', 'label': _t(en: 'Tomato', hi: 'टमाटर', mr: 'टोमॅटो')},
      {'id': 'Soybean', 'label': _t(en: 'Soybean', hi: 'सोयाबीन', mr: 'सोयाबीन')},
      {'id': 'Cotton', 'label': _t(en: 'Cotton', hi: 'कपास', mr: 'कापूस')},
    ];

    return FarmerPageScaffold(
      context: context,
      onRefresh: () async => Future.wait([_loadMandi(), _loadWatchlist()]),
      lang: widget.lang,
      title: _t(
        en: 'Live Mandi Prices (थेट बाजार भाव)',
        hi: 'लाइव मंडी भाव (Live Mandi Prices)',
        mr: 'थेट बाजार भाव (Live Mandi Prices)',
      ),
      subtitle: _t(
        en: 'Open Govt APMC wholesale auction rates & arrivals',
        hi: 'शासकीय एपीएमसी थोक लिलाव दर एवं आवक',
        mr: 'शासकीय एपीएमसी घाऊक लिलाव दर व आवक',
      ),
      icon: Icons.storefront_rounded,
      iconColor: const Color(0xFFA16207),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          farmerTabPills(
            tabs: [
              _t(en: 'Prices', hi: 'भाव', mr: 'भाव'),
              _t(en: 'My Alerts', hi: 'मेरे अलर्ट', mr: 'माझे अलर्ट'),
            ],
            selected: _tab,
            color: const Color(0xFFA16207),
            onTap: (i) => setState(() => _tab = i),
          ),
          if (_tab == 1) ..._buildAlerts() else ...[
          // Section Title Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _t(
                    en: 'Nashik APMC Markets (नाशिक जिल्हा मंडी)',
                    hi: 'नाशिक जिला मंडियां',
                    mr: 'नाशिक जिल्हा बाजार समित्या (APMC)',
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF334155),
                  ),
                ),
              ),
              if (_isRefreshing)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFA16207),
                  ),
                )
              else
                IconButton(
                  onPressed: _refreshMandiLive,
                  icon: const Icon(Icons.refresh_rounded,
                      size: 20, color: Color(0xFFA16207)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: _t(en: 'Sync Govt Rates', hi: 'मंडी दर रीफ्रेश करें', mr: 'थेट दर रीफ्रेश करा'),
                ),
            ],
          ),

          const SizedBox(height: 8),

          // Govt Official Source Metadata Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEFCE8),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFEF08A)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_rounded,
                    color: Color(0xFFA16207), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sourceName,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF713F12),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Reported: $reportedDate • 65.20.92.22:8000/v1/mandi/live',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          color: const Color(0xFF854D0E),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF08A),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Live APMC',
                    style: GoogleFonts.inter(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF713F12),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: commodityFilters.map((f) {
                final isSelected = _selectedCommodity == f['id'];
                return Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: InkWell(
                    onTap: () {
                      setState(() => _selectedCommodity = f['id']!);
                      _loadMandi(commodity: f['id']!);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFFA16207)
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFFA16207)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        f['label']!,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 10),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: Color(0xFFA16207)),
              ),
            )
          else if (_mandiData.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              child: Text(
                _t(
                  en: 'No mandi records found for selected filter.',
                  hi: 'चयनित फसल के लिए कोई मंडी रिकॉर्ड नहीं मिला।',
                  mr: 'निवडलेल्या पिकासाठी बाजार भाव उपलब्ध नाहीत.',
                ),
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
            )
          else
            ..._mandiData.map((item) {
              final isUp = item['isUp'] == true;
              final isGovLive = item['isGovLive'] == true;
              final trendColor =
                  isUp ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
              final modalPrice = item['modalPrice'] ?? 0;
              final minPrice = item['minPrice'] ?? modalPrice;
              final maxPrice = item['maxPrice'] ?? modalPrice;
              final variety = item['variety'] ?? '';
              final grade = item['grade'] ?? '';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isGovLive
                      ? const Color(0xFFFFFDF5)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isGovLive
                        ? const Color(0xFFFDE047)
                        : const Color(0xFFE2E8F0),
                    width: isGovLive ? 1.2 : 1,
                  ),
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
                                item['commodity'] ?? '',
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item['market'] ?? '',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '₹$modalPrice',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              item['unit'] ?? '₹/Qtl',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    if (isGovLive || (variety.isNotEmpty && variety != 'Normal')) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (isGovLive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '🏛️ थेट शासकीय APMC नोंद',
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                            ),
                          if (isGovLive && variety.isNotEmpty)
                            const SizedBox(width: 6),
                          if (variety.isNotEmpty)
                            Text(
                              'प्रकार: $variety',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          if (grade.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text(
                              '• प्रत: $grade',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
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
                              isUp
                                  ? Icons.trending_up_rounded
                                  : Icons.trending_down_rounded,
                              size: 16,
                              color: trendColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              item['trend'] ?? '',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: trendColor,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'किमान ₹$minPrice • कमाल ₹$maxPrice',
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),

          const SizedBox(height: 6),

          // Bottom Quick Sync Action
          InkWell(
            onTap: _isRefreshing ? null : _refreshMandiLive,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFEFCE8),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFEF08A)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.sync_rounded,
                      size: 16, color: Color(0xFFA16207)),
                  const SizedBox(width: 6),
                  Text(
                    _isRefreshing
                        ? _t(
                            en: 'Refreshing Mandi rates from server...',
                            hi: 'सर्वर से मंडी दर अपडेट हो रही है...',
                            mr: 'सर्व्हरवरून थेट दर रीफ्रेश होत आहेत...',
                          )
                        : _t(
                            en: 'Sync Live Mandi Rates (65.20.92.22:8000)',
                            hi: 'लाइव मंडी दर सिंक करें (65.20.92.22:8000)',
                            mr: 'थेट बाजार भाव रीफ्रेश करा (65.20.92.22:8000)',
                          ),
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFA16207),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ],
        ],
      ),
    );
  }

  /// My Alerts tab — watched commodities (GET/POST /v1/mandi/watchlist).
  List<Widget> _buildAlerts() {
    final suggestions = ['Onion', 'Tomato', 'Pomegranate', 'Soybean', 'Cotton', 'Wheat'];
    final watched = _watchlist.map((w) => strOf(w, ['commodity', 'name'])).toSet();
    return [
      farmerCard(
        borderColor: const Color(0xFFFEF08A),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.notifications_active_rounded, color: Color(0xFFA16207), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _t(en: 'Price Alerts', hi: 'भाव अलर्ट', mr: 'भाव अलर्ट'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _t(
                en: 'You get notified when watched mandi rates move.',
                hi: 'निगरानी वाले मंडी भाव बदलने पर सूचना मिलेगी।',
                mr: 'फॉलो केलेले बाजार भाव बदलल्यावर सूचना मिळेल.',
              ),
              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
            ),
            const SizedBox(height: 10),
            if (_watchlist.isEmpty)
              Text(
                _t(en: 'No alerts yet — add a commodity below.', hi: 'अभी कोई अलर्ट नहीं — नीचे से जोड़ें।', mr: 'अजून अलर्ट नाहीत — खालून जोडा.'),
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _watchlist.map((w) {
                  final name = strOf(w, ['commodity', 'name']);
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEFCE8),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFA16207)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.notifications_rounded, size: 13, color: Color(0xFFA16207)),
                        const SizedBox(width: 5),
                        Text(
                          name,
                          style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFA16207)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
      Text(
        _t(en: 'Add commodity alert', hi: 'फसल अलर्ट जोड़ें', mr: 'पीक अलर्ट जोडा'),
        style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: suggestions.where((s) => !watched.contains(s)).map((s) {
          return ActionChip(
            onPressed: () => _addWatch(s),
            avatar: const Icon(Icons.add_alert_rounded, size: 15, color: Color(0xFFA16207)),
            label: Text(s, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFA16207))),
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFFEF08A)),
          );
        }).toList(),
      ),
    ];
  }
}
