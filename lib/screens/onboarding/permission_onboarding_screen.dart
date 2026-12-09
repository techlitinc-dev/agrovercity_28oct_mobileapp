// ==========================================================================
// FIRST-LAUNCH PERMISSION ONBOARDING
// Shown exactly once per install, immediately after the splash decides the
// destination (dashboard / registration / login). Introduces the four
// runtime permissions the app uses — Camera, Photos & Files, Location,
// Microphone — with what each is for, then:
//   - Mobile: an "Allow all" batch request via permission_handler (the OS
//     shows the native dialogs one after another); per-permission status
//     chips update as the user answers. "Blocked" rows get a
//     "Fix in settings" action (permanentlyDenied can't re-prompt).
//   - Web: rows are informational ("Managed by your browser") with a
//     "Try it" hint, since browsers only prompt when a feature is used.
// Continue / Skip both dismiss permanently; everything stays editable in
// Settings > Permissions & Privacy. Shared metadata lives in
// `utils/app_permissions.dart` (same source the settings page uses).
// ==========================================================================

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../farmer/farmer_page_common.dart';
import '../../services/storage_service.dart';
import '../../utils/app_permissions.dart';

class PermissionOnboardingScreen extends StatefulWidget {
  /// Where to go after the user continues / skips.
  final Widget next;
  final String lang;
  const PermissionOnboardingScreen({super.key, required this.next, this.lang = 'en'});

  @override
  State<PermissionOnboardingScreen> createState() => _PermissionOnboardingScreenState();
}

class _PermissionOnboardingScreenState extends State<PermissionOnboardingScreen> {
  static const Color _accent = Color(0xFF2E7D32);

  Map<String, ph.PermissionStatus>? _statuses;
  bool _requesting = false;
  String? _busyKey;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) _loadStatuses();
  }

  Future<void> _loadStatuses() async {
    final map = <String, ph.PermissionStatus>{};
    for (final item in kAppPermissions) {
      map[item.key] = await item.mobile.status;
    }
    if (mounted) setState(() => _statuses = map);
  }

  Future<void> _allowAll() async {
    setState(() => _requesting = true);
    try {
      final results = await [
        for (final item in kAppPermissions) item.mobile,
      ].request();
      if (!mounted) return;
      setState(() {
        _statuses = {
          for (final item in kAppPermissions)
            item.key: results[item.mobile] ?? ph.PermissionStatus.denied,
        };
      });
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  Future<void> _webProbe(AppPermissionItem item) async {
    setState(() => _busyKey = item.key);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    setState(() => _busyKey = null);
    final feature = permissionWebFeatureHint(widget.lang, item.key);
    farmerToast(
      context,
      trLang(
        widget.lang,
        'Your browser will ask when you use $feature. Manage site permissions via the lock icon in the address bar.',
        '$feature उपयोग करने पर ब्राउज़र पूछेगा। पता पट्टी के लॉक आइकन से साइट अनुमतियाँ प्रबंधित करें।',
        '$feature वापरताच ब्राउझर विचारेल. पत्त्याच्या लॉक चिन्हातून साइट परवानग्या व्यवस्थापित करा.',
      ),
      _accent,
    );
  }

  Future<void> _finish() async {
    await StorageService.markPermissionsOnboardingDone();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (context, animation, secondaryAnimation) => widget.next,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loading = !kIsWeb && _statuses == null;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    children: [
                      for (final item in kAppPermissions) _buildRow(item),
                      const SizedBox(height: 12),
                      if (kIsWeb)
                        farmerCard(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.public_rounded,
                                  size: 17, color: Color(0xFF64748B)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  trLang(widget.lang,
                                      'On the web these are site permissions managed by your browser — open the lock icon in the address bar to allow or block camera, microphone and location for this site.',
                                      'वेब पर ये आपके ब्राउज़र द्वारा प्रबंधित साइट अनुमतियाँ हैं — पता पट्टी में लॉक आइकन खोलकर कैमरा, माइक्रोफ़ोन व लोकेशन की अनुमति दें या रोकें।',
                                      'वेबवर हे तुमच्या ब्राउझरद्वारे व्यवस्थापित साइट परवानग्या आहेत — पत्त्याच्या ओळीत लॉक चिन्ह उघडून कॅमेरा, मायक्रोफोन व लोकेशनसह परवानगी द्या किंवा थांबवा.'),
                                  style: GoogleFonts.inter(
                                      fontSize: 11.5, color: const Color(0xFF475569)),
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _accent,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: _requesting ? null : _allowAll,
                            icon: _requesting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.done_all_rounded, size: 18),
                            label: Text(
                              trLang(widget.lang, 'Allow all', 'सभी अनुमतियाँ दें', 'सर्व परवानग्या द्या'),
                              style: GoogleFonts.inter(
                                  fontSize: 13.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          trLang(widget.lang,
                              'You can change these anytime in device settings or Settings > Permissions & Privacy.',
                              'इन्हें कभी भी डिवाइस सेटिंग या सेटिंग > अनुमतियाँ और गोपनीयता में बदला जा सकता है।',
                              'डिव्हाइस सेटिंग किंवा सेटिंग > परवानग्या व गोपनीयता मध्ये हे कधीही बदलता येते.'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                              fontSize: 11, color: const Color(0xFF64748B)),
                        ),
                      ],
                    ],
                  ),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2E7D32), Color(0xFF388E3C), Color(0xFF43A047)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.privacy_tip_outlined, color: Colors.white, size: 26),
              ),
              const SizedBox(height: 12),
              Text(
                trLang(widget.lang, 'Allow app permissions', 'ऐप अनुमतियाँ दें', 'ॲप परवानग्या द्या'),
                style: GoogleFonts.inter(
                    fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                trLang(widget.lang,
                    'AgroVerCity uses these to scan crops, upload documents, show nearby mandi rates and power voice search.',
                    'AgroVerCity इनका उपयोग फसल स्कैन, दस्तावेज़ अपलोड, नज़दीकी मंडी भाव और वॉयस सर्च के लिए करता है।',
                    'AgroVerCity पिक स्कॅन, दस्तऐवज अपलोड, जवळचे बाजार भाव आणि व्हॉइस शोधसाठी यांचा वापर करते.'),
                style: GoogleFonts.inter(
                    fontSize: 12, color: Colors.white.withValues(alpha: 0.9), height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(AppPermissionItem item) {
    final status = kIsWeb ? null : _statuses?[item.key];
    final busy = _busyKey == item.key;
    return farmerCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(item.icon, color: item.color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(item.titleEn,
                          style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1E293B))),
                    ),
                    if (kIsWeb)
                      farmerStatusChip(
                        trLang(widget.lang, 'Browser', 'ब्राउज़र', 'ब्राउझर'),
                        const Color(0xFF64748B),
                      )
                    else if (status != null)
                      _statusChip(status),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  trLang(widget.lang, item.purposeEn,
                      permissionPurposeHi(item.key), permissionPurposeMr(item.key)),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                if (kIsWeb) ...[
                  const SizedBox(height: 8),
                  busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: _accent),
                        )
                      : OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _accent,
                            side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          ),
                          onPressed: () => _webProbe(item),
                          child: Text(
                              trLang(widget.lang, 'Try it', 'आज़माएं', 'वापरून पहा'),
                              style: GoogleFonts.inter(
                                  fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ),
                ] else if (status == ph.PermissionStatus.permanentlyDenied ||
                    status == ph.PermissionStatus.restricted) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade600,
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    ),
                    onPressed: ph.openAppSettings,
                    child: Text(
                        trLang(widget.lang, 'Fix in settings', 'सेटिंग में ठीक करें', 'सेटिंगमध्ये दुरुस्त करा'),
                        style: GoogleFonts.inter(
                            fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(ph.PermissionStatus status) {
    switch (status) {
      case ph.PermissionStatus.granted:
      case ph.PermissionStatus.limited:
        return farmerStatusChip(
          trLang(widget.lang, 'Granted', 'अनुमत', 'मंजूर'), const Color(0xFF047857));
      case ph.PermissionStatus.denied:
        return farmerStatusChip(
          trLang(widget.lang, 'Not requested', 'नहीं मांगी', 'मागितली नाही'),
          const Color(0xFF64748B));
      case ph.PermissionStatus.permanentlyDenied:
      case ph.PermissionStatus.restricted:
        return farmerStatusChip(
          trLang(widget.lang, 'Blocked', 'रोका', 'थांबवले'), const Color(0xFFB91C1C));
      default:
        return farmerStatusChip(status.toString().split('.').last, const Color(0xFF64748B));
    }
  }

  Widget _buildFooter() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: _finish,
                child: Text(
                  trLang(widget.lang, 'Continue', 'जारी रखें', 'पुढे जा'),
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            TextButton(
              onPressed: _finish,
              child: Text(
                trLang(widget.lang, 'Skip for now', 'अभी छोड़ें', 'आत्ताच वगळा'),
                style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
