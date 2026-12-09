// ==========================================================================
// PERMISSIONS & PRIVACY PAGE (app-shell settings)
// The in-app equivalent of Android/iOS "App permissions" and the browser
// "Site permissions" panel: Camera, Photos & Files, Location, Microphone —
// each row shows what the app uses it for, the live status (mobile, via
// permission_handler) and a fix action (request / open app settings).
// Web: browsers do not expose permission state to pages — rows show
// "Managed by your browser" with a per-permission "Try it" probe and
// instructions for the site-settings panel.
// ==========================================================================

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../farmer/farmer_page_common.dart';
import '../../utils/app_permissions.dart';

class PermissionsSettingsPage extends StatefulWidget {
  final String lang;
  const PermissionsSettingsPage({super.key, this.lang = 'en'});

  @override
  State<PermissionsSettingsPage> createState() => _PermissionsSettingsPageState();
}

class _PermissionsSettingsPageState extends State<PermissionsSettingsPage>
    with WidgetsBindingObserver {
  static const Color _accent = Color(0xFF2E7D32);

  static final List<AppPermissionItem> _items = kAppPermissions;

  /// Mobile-only status map (null on web).
  Map<String, ph.PermissionStatus>? _statuses;
  bool _loading = !kIsWeb;
  String? _busyKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) _loadStatuses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check after the user returns from the OS settings / permission dialog.
    if (state == AppLifecycleState.resumed && !kIsWeb) {
      _loadStatuses();
    }
  }

  Future<void> _loadStatuses() async {
    final map = <String, ph.PermissionStatus>{};
    for (final item in _items) {
      map[item.key] = await item.mobile.status;
    }
    if (mounted) {
      setState(() {
        _statuses = map;
        _loading = false;
      });
    }
  }

  Future<void> _request(AppPermissionItem item) async {
    setState(() => _busyKey = item.key);
    try {
      final result = await item.mobile.request();
      if (mounted) {
        setState(() => _statuses?[item.key] = result);
      }
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _openSettings() => ph.openAppSettings();

  /// Web "Try it" — browsers don't expose permission state to pages, so this
  /// explains that the prompt appears when the matching feature is used and
  /// points at the browser's site-settings panel (lock icon in the address bar).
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    children: [
                      for (final item in _items) _buildRow(item),
                      const SizedBox(height: 12),
                      if (!kIsWeb) ...[
                        farmerCard(
                          child: Row(
                            children: [
                              const Icon(Icons.settings_suggest_outlined,
                                  size: 17, color: Color(0xFF64748B)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  trLang(widget.lang,
                                      'All permissions can also be changed anytime in your device settings.',
                                      'सभी अनुमतियाँ आपके डिवाइस सेटिंग में कभी भी बदली जा सकती हैं।',
                                      'सर्व परवानग्या डिव्हाइस सेटिंगमध्ये कधीही बदलता येतात.'),
                                  style: GoogleFonts.inter(
                                      fontSize: 11.5, color: const Color(0xFF475569)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _accent,
                              side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: _openSettings,
                            icon: const Icon(Icons.open_in_new_rounded, size: 16),
                            label: Text(
                              trLang(widget.lang, 'Open device app settings',
                                  'डिवाइस ऐप सेटिंग खोलें', 'डिव्हाइस ॲप सेटिंग उघडा'),
                              style: GoogleFonts.inter(
                                  fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ] else ...[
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
                        ),
                      ],
                    ],
                  ),
          ),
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
                child: const Icon(Icons.privacy_tip_outlined, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Permissions & Privacy', 'अनुमतियाँ और गोपनीयता',
                          'परवानग्या व गोपनीयता'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Camera, files, location & microphone',
                          'कैमरा, फ़ाइलें, लोकेशन व माइक्रोफ़ोन', 'कॅमेरा, फाइलीं, लोकेशन व मायक्रोफोन'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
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
                      // Hindi/Marathi purposes kept concise.
                      _hiPurpose(item.key), _mrPurpose(item.key)),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: _accent),
                        )
                      : kIsWeb
                          ? OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _accent,
                                side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              ),
                              onPressed: () => _webProbe(item),
                              child: Text(trLang(widget.lang, 'Try it', 'आज़माएं', 'वापरून पहा'),
                                  style: GoogleFonts.inter(
                                      fontSize: 11.5, fontWeight: FontWeight.w700)),
                            )
                          : _actionFor(item, status),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _hiPurpose(String key) => permissionPurposeHi(key);

  String _mrPurpose(String key) => permissionPurposeMr(key);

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

  Widget? _actionFor(AppPermissionItem item, ph.PermissionStatus? status) {
    if (status == null) return null;
    switch (status) {
      case ph.PermissionStatus.granted:
      case ph.PermissionStatus.limited:
        return Text(
          trLang(widget.lang, 'No action needed.', 'कोई कार्रवाई नहीं।', 'कोणतीही कृती नाही.'),
          style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
        );
      case ph.PermissionStatus.denied:
        return OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: _accent,
            side: BorderSide(color: _accent.withValues(alpha: 0.5)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          onPressed: () => _request(item),
          child: Text(trLang(widget.lang, 'Allow', 'अनुमति दें', 'परवानगी द्या'),
              style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
        );
      case ph.PermissionStatus.permanentlyDenied:
      case ph.PermissionStatus.restricted:
        return OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red.shade600,
            side: BorderSide(color: Colors.red.shade300),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          onPressed: _openSettings,
          child: Text(trLang(widget.lang, 'Fix in settings', 'सेटिंग में ठीक करें', 'सेटिंगमध्ये दुरुस्त करा'),
              style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
        );
      default:
        return null;
    }
  }
}
