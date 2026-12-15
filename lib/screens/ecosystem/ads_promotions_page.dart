// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Ads & Promotions
// Web parity: /ads (AdsPromotionsView.tsx) — stat cards (Live Campaigns /
// Total Impressions / Clicks), My Campaigns list with Pause/Resume/Delete,
// "Launch New Campaign" form.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AdsPromotionsPage extends StatefulWidget {
  final String lang;
  const AdsPromotionsPage({super.key, this.lang = 'en'});

  @override
  State<AdsPromotionsPage> createState() => _AdsPromotionsPageState();
}

class _AdsPromotionsPageState extends State<AdsPromotionsPage> {
  static const Color _accent = Color(0xFF7E57C2);

  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _myLots = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getMyAds(),
      ApiService.getSellProduceLots(),
    ]);
    if (!mounted) return;
    setState(() {
      _rows = results[0];
      _myLots = results[1];
      _loading = false;
    });
  }

  int get _live => _rows.where((r) => strOf(r, ['status'], 'active') == 'active').length;
  num get _impressions =>
      _rows.fold(0, (s, r) => s + ((r['impressions'] is num) ? r['impressions'] as num : 0));
  num get _clicks => _rows.fold(0, (s, r) => s + ((r['clicks'] is num) ? r['clicks'] as num : 0));

  Future<void> _togglePause(Map<String, dynamic> row) async {
    final id = strOf(row, ['id', 'adId']);
    final paused = strOf(row, ['status']) == 'paused';
    setState(() => _busyId = id);
    try {
      await ApiService.updateAdStatus(id, paused ? 'active' : 'paused');
      if (mounted) {
        farmerToast(
          context,
          paused
              ? trLang(widget.lang, 'Ad "${strOf(row, ['title'])}" resumed.', '"${strOf(row, ['title'])}" फिर शुरू हुई।', '"${strOf(row, ['title'])}" पुन्हा सुरू झाली.')
              : trLang(widget.lang, 'Ad "${strOf(row, ['title'])}" paused.', '"${strOf(row, ['title'])}" रोकी गई।', '"${strOf(row, ['title'])}" थांबवली.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _remove(Map<String, dynamic> row) async {
    final id = strOf(row, ['id', 'adId']);
    final title = strOf(row, ['title']);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          trLang(widget.lang, 'Delete ad campaign "$title"? This cannot be undone.',
              'विज्ञापन अभियान "$title" हटाएं? इसे वापस नहीं किया जा सकता।',
              'जाहिरात मोहीम "$title" हटवायची? हे पूर्ववत होऊ शकत नाही.'),
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE11D48), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = id);
    try {
      await ApiService.deleteAd(id);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Ad campaign "$title" deleted.', 'विज्ञापन अभियान "$title" हटाया गया।', 'जाहिरात मोहीम "$title" हटवली.'),
          _accent,
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Ads & Promotions', 'विज्ञापन और प्रचार', 'जाहिराती व प्रचार'),
      subtitle: trLang(
        widget.lang,
        'Sponsored campaigns for buyers & the Agri Market audience',
        'खरीदारों और Agri Market दर्शकों के लिए स्पॉन्सर्ड अभियान',
        'खरेदीदार व Agri Market प्रेक्षकांसाठी स्पॉन्सर्ड मोहिमा',
      ),
      icon: Icons.campaign_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading campaigns…', 'अभियान लोड हो रहे हैं…', 'मोहिमा लोड होत आहेत…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _openCreate,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(trLang(widget.lang, 'Create Campaign', 'अभियान बनाएं', 'मोहीम तयार करा')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w900),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _stat(trLang(widget.lang, 'Live Campaigns', 'लाइव अभियान', 'लाइव्ह मोहिमा'), '$_live', const Color(0xFF0F172A))),
                    const SizedBox(width: 8),
                    Expanded(child: _stat(trLang(widget.lang, 'Total Impressions', 'कुल इम्प्रेशन', 'एकूण इम्प्रेशन'), '$_impressions', const Color(0xFF047857))),
                    const SizedBox(width: 8),
                    Expanded(child: _stat(trLang(widget.lang, 'Clicks', 'क्लिक', 'क्लिक'), '$_clicks', const Color(0xFF4338CA))),
                  ],
                ),
                const SizedBox(height: 12),
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.gps_fixed_rounded, size: 15, color: Color(0xFF059669)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(trLang(widget.lang, 'My Campaigns', 'मेरे अभियान', 'माझ्या मोहिमा'),
                                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                          ),
                          Text('${_rows.length} ${trLang(widget.lang, 'total', 'कुल', 'एकूण')}',
                              style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_rows.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Column(
                            children: [
                              const Icon(Icons.campaign_outlined, size: 34, color: Color(0xFFCBD5E1)),
                              const SizedBox(height: 6),
                              Text(trLang(widget.lang, 'No campaigns yet', 'अभी कोई अभियान नहीं', 'अजून कोणतीही मोहीम नाही'),
                                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
                              const SizedBox(height: 3),
                              Text(
                                trLang(
                                  widget.lang,
                                  'Create your first promotion to reach buyers, transporters and the Agri Market audience.',
                                  'खरीदारों, ट्रांसपोर्टरों और Agri Market दर्शकों तक पहुंचने के लिए अपना पहला प्रचार बनाएं।',
                                  'खरेदीदार, ट्रान्सपोर्टर व Agri Market प्रेक्षकांपर्यंत पोहोचण्यासाठी तुमचा पहिला प्रचार तयार करा.',
                                ),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        )
                      else
                        ..._rows.map(_campaignRow),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(value, style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  Widget _campaignRow(Map<String, dynamic> row) {
    final status = strOf(row, ['status'], 'active');
    final imps = row['impressions'] is num ? row['impressions'] as num : 0;
    final clks = row['clicks'] is num ? row['clicks'] as num : 0;
    final ctr = imps > 0 ? '${((clks / imps) * 100).toStringAsFixed(1)}%' : '—';
    final banner = strOf(row, ['bannerUrl']);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (banner.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(banner, width: 64, height: 48, fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink()),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(strOf(row, ['title']),
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
                        ),
                        const SizedBox(width: 6),
                        farmerStatusChip(status, status == 'active' ? const Color(0xFF059669) : const Color(0xFFB45309)),
                      ],
                    ),
                    if (strOf(row, ['headline']).isNotEmpty)
                      Text(strOf(row, ['headline']),
                          style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF065F46))),
                    if (strOf(row, ['description']).isNotEmpty)
                      Text(strOf(row, ['description']),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B))),
                    Text(
                      '${strOf(row, ['targetType'])}${strOf(row, ['targetId']).isNotEmpty ? ' #${strOf(row, ['targetId'])}' : ''} · ${trLang(widget.lang, 'budget', 'बजट', 'बजेट')} ₹${row['budgetRupees'] ?? 0}',
                      style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _metric(trLang(widget.lang, 'Impressions', 'इम्प्रेशन', 'इम्प्रेशन'), '$imps'),
              const SizedBox(width: 14),
              _metric(trLang(widget.lang, 'Clicks', 'क्लिक', 'क्लिक'), '$clks'),
              const SizedBox(width: 14),
              _metric('CTR', ctr),
              const Spacer(),
              if (status == 'active' || status == 'paused')
                OutlinedButton.icon(
                  onPressed: _busyId != null ? null : () => _togglePause(row),
                  icon: Icon(status == 'paused' ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 12),
                  label: Text(status == 'paused'
                      ? trLang(widget.lang, 'Resume', 'फिर शुरू', 'पुन्हा सुरू')
                      : trLang(widget.lang, 'Pause', 'रोकें', 'थांबवा')),
                  style: _tinyOutline(),
                ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: _busyId != null ? null : () => _remove(row),
                icon: const Icon(Icons.delete_outline_rounded, size: 12),
                label: Text(trLang(widget.lang, 'Delete', 'हटाएं', 'हटवा')),
                style: _tinyOutline(color: const Color(0xFFE11D48)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
        Text(value, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFF1E293B))),
      ],
    );
  }

  ButtonStyle _tinyOutline({Color color = const Color(0xFF475569)}) {
    return OutlinedButton.styleFrom(
      foregroundColor: color,
      side: const BorderSide(color: Color(0xFFE2E8F0)),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      textStyle: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  void _openCreate() {
    final titleCtrl = TextEditingController();
    final headlineCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final bannerCtrl = TextEditingController();
    String targetType = _myLots.isNotEmpty ? 'lot' : 'external';
    String targetId = _myLots.isNotEmpty ? strOf(_myLots.first, ['id', '_id']) : '';
    // Empty by default (2026-12-15) — validation below enforces the ₹500 min.
    final budgetCtrl = TextEditingController();
    var saving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final valid = titleCtrl.text.trim().isNotEmpty &&
              headlineCtrl.text.trim().isNotEmpty &&
              (double.tryParse(budgetCtrl.text) ?? 0) >= 500 &&
              (targetType != 'lot' || targetId.isNotEmpty);
          return AlertDialog(
            title: Text(trLang(widget.lang, 'Launch New Campaign', 'नया अभियान शुरू करें', 'नवीन मोहीम सुरू करा'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Campaign Title *', 'अभियान शीर्षक *', 'मोहीम शीर्षक *')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: headlineCtrl,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Ad Headline *', 'विज्ञापन शीर्षक *', 'जाहिरात शीर्षक *')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Description', 'विवरण', 'वर्णन')),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: targetType,
                    isExpanded: true,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Promotion Target', 'प्रचार लक्ष्य', 'प्रचार लक्ष्य')),
                    items: [
                      DropdownMenuItem(
                          value: 'lot',
                          child: Text(trLang(widget.lang, 'My Produce Lot', 'मेरा उत्पाद लॉट', 'माझा उत्पादन लॉट'),
                              style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(
                          value: 'external',
                          child: Text(
                              trLang(widget.lang, 'External Link / General Promotion', 'बाहरी लिंक / सामान्य प्रचार', 'बाह्य लिंक / सामान्य प्रचार'),
                              style: const TextStyle(fontSize: 12))),
                    ],
                    onChanged: (v) => setDlg(() {
                      targetType = v ?? 'external';
                      targetId = targetType == 'lot' && _myLots.isNotEmpty
                          ? strOf(_myLots.first, ['id', '_id'])
                          : '';
                    }),
                  ),
                  const SizedBox(height: 10),
                  if (targetType == 'lot')
                    DropdownButtonFormField<String>(
                      initialValue: targetId.isEmpty ? null : targetId,
                      isExpanded: true,
                      decoration: farmerInputDeco(trLang(widget.lang, 'Linked Lot *', 'लिंक किया लॉट *', 'लिंक केलेला लॉट *')),
                      items: _myLots.isEmpty
                          ? [
                              DropdownMenuItem(
                                  value: '',
                                  child: Text(
                                      trLang(widget.lang, 'No open lots — post a lot first',
                                          'कोई खुला लॉट नहीं — पहले लॉट पोस्ट करें',
                                          'खुला लॉट नाही — आधी लॉट पोस्ट करा'),
                                      style: const TextStyle(fontSize: 12)))
                            ]
                          : _myLots
                              .map((l) => DropdownMenuItem(
                                    value: strOf(l, ['id', '_id']),
                                    child: Text(
                                      '${strOf(l, ['crop'], 'Lot')} · ${l['quantity'] ?? l['quantityQuintal'] ?? 0} q',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ))
                              .toList(),
                      onChanged: (v) => setDlg(() => targetId = v ?? ''),
                    )
                  else
                    TextField(
                      controller: TextEditingController(text: targetId),
                      onChanged: (v) => targetId = v,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Reference (optional)', 'संदर्भ (वैकल्पिक)', 'संदर्भ (ऐच्छिक)'),
                        hint: 'https:// or campaign reference',
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bannerCtrl,
                    decoration: farmerInputDeco(trLang(widget.lang, 'Banner Image URL', 'बैनर छवि URL', 'बॅनर प्रतिमा URL')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: budgetCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDlg(() {}),
                    decoration: farmerInputDeco(trLang(widget.lang, 'Budget (₹) * (min 500)', 'बजट (₹) * (न्यूनतम 500)', 'बजेट (₹) * (किमान 500)'), hint: trLang(widget.lang, 'e.g. 500', 'जैसे 500', 'उदा. 500')),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
                onPressed: (!valid || saving)
                    ? null
                    : () async {
                        setDlg(() => saving = true);
                        try {
                          await ApiService.createAd(
                            title: titleCtrl.text.trim(),
                            headline: headlineCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            bannerUrl: bannerCtrl.text.trim(),
                            targetType: targetType,
                            targetId: targetId.trim(),
                            budgetRupees: double.tryParse(budgetCtrl.text) ?? 500,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(
                                widget.lang,
                                'Ad campaign "${titleCtrl.text.trim()}" launched.',
                                'विज्ञापन अभियान "${titleCtrl.text.trim()}" शुरू हुआ।',
                                'जाहिरात मोहीम "${titleCtrl.text.trim()}" सुरू झाली.',
                              ),
                              _accent,
                            );
                          }
                          await _load();
                        } on ApiException catch (e) {
                          setDlg(() => saving = false);
                          if (ctx.mounted) farmerToast(ctx, e.message, Colors.red.shade700);
                        }
                      },
                child: Text(saving
                    ? trLang(widget.lang, 'Publishing…', 'प्रकाशित हो रहा है…', 'प्रसिद्ध होत आहे…')
                    : trLang(widget.lang, 'Publish Campaign', 'अभियान प्रकाशित करें', 'मोहीम प्रसिद्ध करा')),
              ),
            ],
          );
        },
      ),
    );
  }
}
