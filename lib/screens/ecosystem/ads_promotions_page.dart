// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Ads & Promotions
// Web parity: /ads (AdsPromotionsView.tsx) — stat cards (Live Campaigns /
// Total Impressions / Clicks), My Campaigns list with Pause/Resume/Delete,
// "Launch New Campaign" form.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../utils/upload_guard.dart';
import '../farmer/farmer_page_common.dart';
import '../../widgets/media_picker_sheet.dart';

/// A promotion-target family offered in the Launch New Campaign form —
/// resolved live against the caller's own listings (only families with at
/// least one listing are offered).
class _AdTargetFamily {
  final String type;
  final String label;
  final List<Map<String, dynamic>> items;
  final String Function(Map<String, dynamic>) itemId;
  final String Function(Map<String, dynamic>) itemLabel;
  final String emptyHint;

  const _AdTargetFamily({
    required this.type,
    required this.label,
    required this.items,
    required this.itemId,
    required this.itemLabel,
    required this.emptyHint,
  });
}

_AdTargetFamily? _adFamilyFor(List<_AdTargetFamily> families, String type) {
  for (final f in families) {
    if (f.type == type) return f;
  }
  return null;
}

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
  List<Map<String, dynamic>> _myVehicles = [];
  List<Map<String, dynamic>> _myFleet = [];
  List<Map<String, dynamic>> _myCourses = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    // Every listing family feeds the Promotion Target dropdown; each getter
    // degrades to [] on failure/wrong persona.
    final results = await Future.wait([
      ApiService.getMyAds(),
      ApiService.getSellProduceLots(),
      ApiService.getMyTransportVehicles(),
      ApiService.getEquipmentFleet(),
      ApiService.getMyCourses(),
    ]);
    if (!mounted) return;
    setState(() {
      _rows = results[0];
      _myLots = results[1];
      _myVehicles = results[2];
      _myFleet = results[3];
      _myCourses = results[4];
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
    final refCtrl = TextEditingController();
    // Empty by default (2026-12-15) — validation below enforces the ₹500 min.

    // Promotion-target families (2026-12-19): the server accepts
    // lot/vehicle/equipment/course/external/… (AdTargetType); each entry
    // below resolves live against the caller's own listings and only
    // families WITH listings are offered.
    final families = <_AdTargetFamily>[
      _AdTargetFamily(
        type: 'lot',
        label: trLang(widget.lang, 'My Produce Lot', 'मेरा उत्पाद लॉट', 'माझा उत्पादन लॉट'),
        items: _myLots,
        itemId: (l) => strOf(l, ['id', '_id']),
        itemLabel: (l) => '${strOf(l, ['crop'], 'Lot')} · ${l['quantity'] ?? l['quantityQuintal'] ?? 0} q',
        emptyHint: trLang(widget.lang, 'No open lots — post a lot first',
            'कोई खुला लॉट नहीं — पहले लॉट पोस्ट करें', 'खुला लॉट नाही — आधी लॉट पोस्ट करा'),
      ),
      _AdTargetFamily(
        type: 'vehicle',
        label: trLang(widget.lang, 'My Vehicle', 'मेरा वाहन', 'माझे वाहन'),
        items: _myVehicles,
        itemId: (v) => strOf(v, ['id', '_id']),
        itemLabel: (v) => '${strOf(v, ['type', 'vehicleType', 'name'], 'Vehicle')}${strOf(v, ['vehicleNo', 'registrationNumber']).isNotEmpty ? ' · ${strOf(v, ['vehicleNo', 'registrationNumber'])}' : ''}',
        emptyHint: trLang(widget.lang, 'No vehicles yet — register a vehicle first',
            'अभी कोई वाहन नहीं — पहले वाहन जोड़ें', 'अद्याप वाहन नाही — आधी वाहन नोंदवा'),
      ),
      _AdTargetFamily(
        type: 'equipment',
        label: trLang(widget.lang, 'My Equipment', 'मेरा उपकरण', 'माझे उपकरण'),
        items: _myFleet,
        itemId: (e) => strOf(e, ['id', '_id']),
        itemLabel: (e) => '${strOf(e, ['name'], 'Equipment')}${strOf(e, ['type']).isNotEmpty ? ' · ${strOf(e, ['type'])}' : ''}',
        emptyHint: trLang(widget.lang, 'No equipment yet — list a machine first',
            'अभी कोई उपकरण नहीं — पहले मशीन सूचीबद्ध करें', 'अद्याप उपकरण नाही — आधी यंत्र नोंदवा'),
      ),
      _AdTargetFamily(
        type: 'course',
        label: trLang(widget.lang, 'My Course', 'मेरा कोर्स', 'माझा कोर्स'),
        items: _myCourses,
        itemId: (c) => strOf(c, ['id', '_id']),
        itemLabel: (c) => strOf(c, ['title', 'name'], 'Course'),
        emptyHint: trLang(widget.lang, 'No courses yet — create a course first',
            'अभी कोई कोर्स नहीं — पहले कोर्स बनाएं', 'अद्याप कोर्स नाही — आधी कोर्स तयार करा'),
      ),
    ];
    final available = families.where((f) => f.items.isNotEmpty).toList();
    var targetType = available.isNotEmpty ? available.first.type : 'external';
    var targetId = available.isNotEmpty ? available.first.itemId(available.first.items.first) : '';

    final budgetCtrl = TextEditingController();
    var saving = false;
    String? uploadedBannerUrl;
    var uploading = false;

    Future<void> pickBanner(StateSetter setDlg) async {
      try {
        // 2026-12-19: both options — system camera or gallery.
        final picked = await pickImageWithSource(context, lang: widget.lang, imageQuality: 82);
        if (picked == null) return;
        setDlg(() => uploading = true);
        var bytes = await picked.readAsBytes();
        // Server upload cap is 5 MB — re-encode if the compressed photo is
        // still oversized (large PNG screenshots etc.).
        final prepared = await prepareUploadBytes(bytes, picked.name);
        bytes = prepared.bytes;
        if (bytes.length > uploadCapBytes) {
          throw ApiException(trLang(widget.lang, 'Image is over 5 MB even after compressing — pick a smaller photo.',
              'इमेज संपीड़न के बाद भी 5 MB से बड़ी है — छोटी फोटो चुनें।',
              'प्रतिमा कॉम्प्रेसनंतरही 5 MB पेक्षा मोठी आहे — छोटी फोटो निवडा.'));
        }
        final url = await ApiService.uploadAvatarImage(bytes: bytes, filename: prepared.filename);
        uploadedBannerUrl = url;
        bannerCtrl.text = url;
        setDlg(() => uploading = false);
      } catch (e) {
        setDlg(() => uploading = false);
        if (mounted) {
          farmerToast(context, e is ApiException ? e.message : trLang(widget.lang, 'Image upload failed — try the URL field.', 'छवि अपलोड विफल — URL फ़ील्ड आज़माएं।', 'प्रतिमा अपलोड अयशस्वी — URL तपासा.'), Colors.red.shade700);
        }
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          // Server mins (AdCampaignCreateIn, live-verified 2026-12-19):
          // title ≥3, headline ≥5, bannerUrl ≥5 (REQUIRED), budget ≥500 here.
          final family = _adFamilyFor(families, targetType);
          final valid = titleCtrl.text.trim().length >= 3 &&
              headlineCtrl.text.trim().length >= 5 &&
              bannerCtrl.text.trim().length >= 5 &&
              (double.tryParse(budgetCtrl.text) ?? 0) >= 500 &&
              (family == null || targetId.isNotEmpty);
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
                      for (final f in available)
                        DropdownMenuItem(value: f.type, child: Text(f.label, style: const TextStyle(fontSize: 12))),
                      DropdownMenuItem(
                          value: 'external',
                          child: Text(
                              trLang(widget.lang, 'External Link / General Promotion', 'बाहरी लिंक / सामान्य प्रचार', 'बाह्य लिंक / सामान्य प्रचार'),
                              style: const TextStyle(fontSize: 12))),
                    ],
                    onChanged: (v) => setDlg(() {
                      targetType = v ?? 'external';
                      final f = _adFamilyFor(families, targetType);
                      targetId = f != null && f.items.isNotEmpty ? f.itemId(f.items.first) : '';
                      refCtrl.clear();
                    }),
                  ),
                  const SizedBox(height: 10),
                  if (family != null)
                    Builder(builder: (_) {
                      // Only ids that actually exist in the user's listings —
                      // a stale/deleted id would crash the dropdown assertion
                      // and the server would 404 AD_TARGET_NOT_FOUND anyway.
                      final ids = family.items
                          .map((l) => family.itemId(l))
                          .where((id) => id.isNotEmpty)
                          .toList();
                      final initial = ids.contains(targetId) ? targetId : (ids.isNotEmpty ? ids.first : null);
                      return DropdownButtonFormField<String>(
                        initialValue: initial,
                        isExpanded: true,
                        decoration: farmerInputDeco('${family.label} *'),
                        items: family.items
                            .map((l) => DropdownMenuItem(
                                  value: family.itemId(l),
                                  child: Text(family.itemLabel(l),
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12)),
                                ))
                            .where((i) => (i.value ?? '').isNotEmpty)
                            .toList(),
                        onChanged: (v) => setDlg(() => targetId = v ?? ''),
                      );
                    })
                  else
                    TextField(
                      controller: refCtrl,
                      onChanged: (v) => targetId = v,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Reference (optional)', 'संदर्भ (वैकल्पिक)', 'संदर्भ (ऐच्छिक)'),
                        hint: 'https:// or campaign reference',
                      ),
                    ),
                  const SizedBox(height: 10),
                  // Banner: upload an image (fills the URL) or paste a URL —
                  // the server REQUIRES bannerUrl (min 5 chars).
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: bannerCtrl,
                          onChanged: (_) => setDlg(() {}),
                          decoration: farmerInputDeco(trLang(widget.lang, 'Banner Image URL *', 'बैनर छवि URL *', 'बॅनर प्रतिमा URL *')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: uploading ? null : () => pickBanner(setDlg),
                        icon: uploading
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.upload_rounded, size: 14),
                        label: Text(uploading
                            ? trLang(widget.lang, 'Uploading…', 'अपलोड हो रहा है…', 'अपलोड होत आहे…')
                            : trLang(widget.lang, 'Upload', 'अपलोड', 'अपलोड')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                          textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),
                  if (uploadedBannerUrl != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(uploadedBannerUrl!, height: 90, fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink()),
                    ),
                  ],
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
