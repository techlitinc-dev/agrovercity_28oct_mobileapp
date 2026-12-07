// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Saved & Following
// Web parity: /saved (SavedPage.tsx) — tabs Saved Items / Followed People /
// Saved Searches / Alerts with remove/unfollow actions.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class SavedFollowingPage extends StatefulWidget {
  final String lang;
  const SavedFollowingPage({super.key, this.lang = 'en'});

  @override
  State<SavedFollowingPage> createState() => _SavedFollowingPageState();
}

class _SavedFollowingPageState extends State<SavedFollowingPage> {
  static const Color _accent = Color(0xFF059669);

  int _tab = 0; // items / people / searches / alerts
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _people = [];
  List<Map<String, dynamic>> _searches = [];
  List<Map<String, dynamic>> _alerts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getSavedItemsRaw(),
      ApiService.getFollowsRaw(),
      ApiService.getSavedSearches(),
      ApiService.getProductAlerts(),
    ]);
    if (!mounted) return;
    setState(() {
      _items = results[0];
      _people = results[1];
      _searches = results[2];
      _alerts = results[3];
      _loading = false;
    });
  }

  String _kindLabel(String kind) => switch (kind) {
        'mandi-rate' => trLang(widget.lang, 'Mandi Rate', 'मंडी भाव', 'बाजारभाव'),
        'tree' => trLang(widget.lang, 'Tree', 'वृक्ष', 'वृक्ष'),
        'article' => trLang(widget.lang, 'Article', 'लेख', 'लेख'),
        'ad' => trLang(widget.lang, 'Ad', 'जाहिरात', 'जाहिरात'),
        _ => kind,
      };

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (trLang(widget.lang, 'Saved Items', 'सहेजे आइटम', 'जतन केलेले आयटम'), Icons.bookmark_rounded),
      (trLang(widget.lang, 'Followed People', 'फॉलो किए लोग', 'फॉलो केलेली व्यक्ती'), Icons.group_rounded),
      (trLang(widget.lang, 'Saved Searches', 'सहेजी खोजें', 'जतन केलेले शोध'), Icons.search_rounded),
      (trLang(widget.lang, 'Alerts', 'अलर्ट', 'अलर्ट'), Icons.notifications_rounded),
    ];
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Saved & Following', 'सहेजे और फॉलोइंग', 'जतन केलेले व फॉलोइंग'),
      subtitle: trLang(
        widget.lang,
        'Bookmarks, followed profiles, saved searches & product alerts',
        'बुकमार्क, फॉलो किए प्रोफ़ाइल, सहेजी खोजें और प्रोडक्ट अलर्ट',
        'बुकमार्क, फॉलो केलेली प्रोफाइल, जतन केलेले शोध व प्रोडक्ट अलर्ट',
      ),
      icon: Icons.bookmark_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < tabs.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GestureDetector(
                            onTap: () => setState(() => _tab = i),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: _tab == i ? _accent : Colors.white,
                                border: Border.all(
                                    color: _tab == i ? _accent : const Color(0xFFE2E8F0)),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                children: [
                                  Icon(tabs[i].$2,
                                      size: 13,
                                      color: _tab == i ? Colors.white : const Color(0xFF64748B)),
                                  const SizedBox(width: 5),
                                  Text(
                                    tabs[i].$1,
                                    style: GoogleFonts.inter(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: _tab == i ? Colors.white : const Color(0xFF64748B)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_tab == 0) _itemsTab(),
                if (_tab == 1) _peopleTab(),
                if (_tab == 2) _searchesTab(),
                if (_tab == 3) _alertsTab(),
              ],
            ),
    );
  }

  Widget _sectionCard(String title, int count, Widget child) {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('$title ($count)',
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _emptyNote(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(text,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8))),
      );

  Widget _removeBtn(VoidCallback onTap, {String? label}) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.delete_outline_rounded, size: 13),
      label: label != null ? Text(label) : const SizedBox.shrink(),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFE11D48),
        side: const BorderSide(color: Color(0xFFFECDD3)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    );
  }

  // 1. Saved Items (web verbatim empty state)
  Widget _itemsTab() {
    return _sectionCard(trLang(widget.lang, 'Saved Items', 'सहेजे आइटम', 'जतन केलेले आयटम'), _items.length,
        _items.isEmpty
            ? _emptyNote(trLang(
                widget.lang,
                'Nothing saved yet — bookmark mandi rates, trees, articles, or ads across the app and they appear here.',
                'अभी कुछ सहेजा नहीं — ऐप में मंडी भाव, वृक्ष, लेख या जाहिरातें बुकमार्क करें, वे यहां दिखेंगी।',
                'अजून काही जतन केलेले नाही — ॲपमध्ये बाजारभाव, वृक्ष, लेख किंवा जाहिराती बुकमार्क करा, त्या येथे दिसतील.',
              ))
            : Column(
                children: _items.map((s) {
                  final kind = strOf(s, ['kind'], 'item');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(strOf(s, ['title', 'refId'], trLang(widget.lang, 'Saved item', 'सहेजा आइटम', 'जतन केलेला आयटम')),
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                      fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                              Text(
                                '${_kindLabel(kind)}${strOf(s, ['createdAt']).isNotEmpty ? ' • ${trLang(widget.lang, 'saved', 'सहेजा', 'जतन')} ${strOf(s, ['createdAt']).split('T').first}' : ''}',
                                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                              ),
                            ],
                          ),
                        ),
                        _removeBtn(() async {
                          final ok = await ApiService.unsaveItem(kind, strOf(s, ['refId']));
                          if (mounted) {
                            farmerToast(
                                context,
                                ok
                                    ? trLang(widget.lang, 'Saved item removed.', 'सहेजा आइटम हटाया गया।', 'जतन केलेला आयटम हटवला.')
                                    : trLang(widget.lang, 'Could not remove — try again.', 'हटाया नहीं गया — फिर प्रयास करें।', 'हटवता आले नाही — पुन्हा प्रयत्न करा.'),
                                ok ? _accent : Colors.red.shade700);
                          }
                          await _load();
                        }),
                      ],
                    ),
                  );
                }).toList(),
              ));
  }

  // 2. Followed People
  Widget _peopleTab() {
    return _sectionCard(trLang(widget.lang, 'Followed People', 'फॉलो किए लोग', 'फॉलो केलेली व्यक्ती'), _people.length,
        _people.isEmpty
            ? _emptyNote(trLang(
                widget.lang,
                'You are not following anyone yet — follow farmers, traders, or transporters to see their activity here.',
                'आप अभी किसी को फॉलो नहीं करते — किसान, व्यापारी या ट्रांसपोर्टर को फॉलो करें।',
                'तुम्ही अजून कोणालाही फॉलो केलेले नाही — शेतकरी, व्यापारी किंवा ट्रान्सपोर्टरना फॉलो करा.',
              ))
            : Column(
                children: _people.map((p) {
                  final name = strOf(p, ['name', 'fullName'], trLang(widget.lang, 'User', 'उपयोगकर्ता', 'वापरकर्ता'));
                  final persona = strOf(p, ['persona', 'profile']);
                  final rating = p['rating'];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: const Color(0xFFD1FAE5),
                          child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U',
                              style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: _accent, fontSize: 13)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                      fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                              Row(
                                children: [
                                  if (persona.isNotEmpty)
                                    Text(persona,
                                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
                                  if (rating is num) ...[
                                    const SizedBox(width: 4),
                                    ...List.generate(
                                      5,
                                      (i) => Icon(
                                        i < rating.round() ? Icons.star_rounded : Icons.star_border_rounded,
                                        size: 11,
                                        color: const Color(0xFFF59E0B),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (strOf(p, ['since', 'createdAt']).isNotEmpty)
                                Text(
                                  '${trLang(widget.lang, 'Following since', 'से फॉलो कर रहे हैं', 'पासून फॉलो करत आहात')} ${strOf(p, ['since', 'createdAt']).split('T').first}',
                                  style: GoogleFonts.inter(fontSize: 8.5, color: const Color(0xFF94A3B8)),
                                ),
                            ],
                          ),
                        ),
                        _removeBtn(() async {
                          final ok = await ApiService.unfollowUser(strOf(p, ['userId', 'id']));
                          if (mounted) {
                            farmerToast(
                                context,
                                ok
                                    ? trLang(widget.lang, 'Unfollowed.', 'अनफॉलो किया।', 'अनफॉलो केले.')
                                    : trLang(widget.lang, 'Could not unfollow — try again.', 'अनफॉलो नहीं हुआ — फिर प्रयास करें।', 'अनफॉलो झाले नाही — पुन्हा प्रयत्न करा.'),
                                ok ? _accent : Colors.red.shade700);
                          }
                          await _load();
                        }, label: trLang(widget.lang, 'Unfollow', 'अनफॉलो', 'अनफॉलो')),
                      ],
                    ),
                  );
                }).toList(),
              ));
  }

  // 3. Saved Searches
  Widget _searchesTab() {
    return _sectionCard(trLang(widget.lang, 'Saved Searches', 'सहेजी खोजें', 'जतन केलेले शोध'), _searches.length,
        _searches.isEmpty
            ? _emptyNote(trLang(
                widget.lang,
                'No saved searches yet — save a crop or mandi filter from discovery and it appears here with harvest-window alerts.',
                'अभी कोई सहेजी खोज नहीं — डिस्कवरी से फसल या मंडी फ़िल्टर सहेजें।',
                'अजून जतन केलेला शोध नाही — डिस्कव्हरीतून पीक किंवा बाजार फिल्टर जतन करा.',
              ))
            : Column(
                children: _searches.map((s) {
                  final parts = [strOf(s, ['queryText']), strOf(s, ['crop']), strOf(s, ['variety'])]
                      .where((e) => e.isNotEmpty)
                      .toList();
                  final place = [strOf(s, ['district']), strOf(s, ['state'])]
                      .where((e) => e.isNotEmpty)
                      .join(', ');
                  if (place.isNotEmpty) parts.add(place);
                  final summary = parts.isEmpty
                      ? trLang(widget.lang, 'Saved filters', 'सहेजे फ़िल्टर', 'जतन केलेले फिल्टर')
                      : parts.join(' • ');
                  final alertsOn = s['alertsEnabled'] == true;
                  final window = s['harvestWindowDays'];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.search_rounded, size: 13, color: Color(0xFF059669)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(summary,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                            fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                  ),
                                ],
                              ),
                              Text(
                                '${alertsOn ? trLang(widget.lang, 'Harvest alerts on', 'हार्वेस्ट अलर्ट चालू', 'हार्व्हेस्ट अलर्ट चालू') : trLang(widget.lang, 'Alerts off', 'अलर्ट बंद', 'अलर्ट बंद')}'
                                '${window is num && window > 0 ? ' • ${window}d ${trLang(widget.lang, 'window', 'विंडो', 'विंडो')}' : ''}',
                                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                              ),
                            ],
                          ),
                        ),
                        _removeBtn(() async {
                          final ok = await ApiService.deleteSavedSearch(strOf(s, ['id', '_id']));
                          if (mounted) {
                            farmerToast(
                                context,
                                ok
                                    ? trLang(widget.lang, 'Saved search deleted.', 'सहेजी खोज हटाई गई।', 'जतन केलेला शोध हटवला.')
                                    : trLang(widget.lang, 'Could not delete — try again.', 'हटाया नहीं गया — फिर प्रयास करें।', 'हटवता आले नाही — पुन्हा प्रयत्न करा.'),
                                ok ? _accent : Colors.red.shade700);
                          }
                          await _load();
                        }),
                      ],
                    ),
                  );
                }).toList(),
              ));
  }

  // 4. Product Alerts
  Widget _alertsTab() {
    return _sectionCard(trLang(widget.lang, 'Product Alerts', 'प्रोडक्ट अलर्ट', 'प्रोडक्ट अलर्ट'), _alerts.length,
        _alerts.isEmpty
            ? _emptyNote(trLang(
                widget.lang,
                'Follow price drops and restocks from any product page. Browse the Agri Market →',
                'किसी भी प्रोडक्ट पेज से प्राइस ड्रॉप और रीस्टॉक फॉलो करें। Agri Market देखें →',
                'कोणत्याही प्रोडक्ट पेजवरून प्राइस ड्रॉप व रीस्टॉक फॉलो करा. Agri Market पहा →',
              ))
            : Column(
                children: _alerts.map((a) {
                  final kinds = a['kinds'] is List ? (a['kinds'] as List).map((e) => '$e').toList() : <String>[];
                  String kindLabel(String k) => switch (k) {
                        'price_drop' => trLang(widget.lang, 'Price drop', 'प्राइस ड्रॉप', 'प्राइस ड्रॉप'),
                        'restock' => trLang(widget.lang, 'Restock', 'रीस्टॉक', 'रीस्टॉक'),
                        'back_in_season' => trLang(widget.lang, 'Back in season', 'सीज़न में वापस', 'हंगामात परत'),
                        _ => k,
                      };
                  final stock = a['stockQty'];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(strOf(a, ['name'], trLang(widget.lang, 'Product', 'प्रोडक्ट', 'प्रोडक्ट')),
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                      fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                              Text(
                                '₹${a['price'] ?? '—'}'
                                '${stock is num ? (stock > 0 ? ' • $stock ${trLang(widget.lang, 'in stock', 'स्टॉक में', 'स्टॉकमध्ये')}' : ' • ${trLang(widget.lang, 'out of stock', 'स्टॉक खत्म', 'स्टॉक संपला')}') : ''}'
                                '${strOf(a, ['since']).isNotEmpty ? ' • ${trLang(widget.lang, 'since', 'से', 'पासून')} ${strOf(a, ['since']).split('T').first}' : ''}',
                                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                              ),
                              if (kinds.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Wrap(
                                    spacing: 4,
                                    children: kinds
                                        .map((k) => farmerStatusChip(kindLabel(k), const Color(0xFFB45309)))
                                        .toList(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _removeBtn(() async {
                          final ok = await ApiService.removeProductAlert(strOf(a, ['productId', 'id']));
                          if (mounted) {
                            farmerToast(
                                context,
                                ok
                                    ? trLang(widget.lang, 'Alert removed.', 'अलर्ट हटाया गया।', 'अलर्ट हटवला.')
                                    : trLang(widget.lang, 'Could not remove — try again.', 'हटाया नहीं गया — फिर प्रयास करें।', 'हटवता आले नाही — पुन्हा प्रयत्न करा.'),
                                ok ? _accent : Colors.red.shade700);
                          }
                          await _load();
                        }, label: trLang(widget.lang, 'Remove', 'हटाएं', 'हटवा')),
                      ],
                    ),
                  );
                }).toList(),
              ));
  }
}
