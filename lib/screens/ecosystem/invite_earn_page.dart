// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Invite & Earn
// Web parity: /farmer/referrals (ReferralsView.tsx) — stat cards, invite
// code banner, direct invite (whatsapp/sms), referred farmers list.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class InviteEarnPage extends StatefulWidget {
  final String lang;
  const InviteEarnPage({super.key, this.lang = 'en'});

  @override
  State<InviteEarnPage> createState() => _InviteEarnPageState();
}

/// 2026-12-25: the dead-domain rewrite is domain-AGNOSTIC. The server once
/// hardcoded the never-registered `agrovercity.in` (NXDOMAIN → "site can't
/// be reached"); if its env now emits any OTHER unroutable host, we still
/// replace the link. Only links pointing at the API's own host (i.e. the
/// website served beside it, port 5173 — verified live) are kept.
String fixedInviteLink({
  required String apiBase,
  required String inviteCode,
  required String link,
}) {
  if (inviteCode.isEmpty) return link;
  final b = apiBase;
  final i = b.lastIndexOf(':');
  final host = i > 4 ? b.substring(0, i) : b;
  String fallback() => '$host:5173/register?ref=$inviteCode';
  if (link.isEmpty || link.contains('agrovercity.in')) return fallback();
  try {
    final uri = Uri.parse(link);
    if (uri.host != Uri.parse(apiBase).host) return fallback();
  } catch (_) {
    return fallback();
  }
  return link;
}

/// The WhatsApp-ready invite message: every URL rewritten via
/// [fixedInviteLink], and — when the server's message carries no URL at all —
/// the working register link appended so the share can never go out link-less.
String fixedInviteMessage({
  required String apiBase,
  required String inviteCode,
  required String serverMessage,
}) {
  var msg = serverMessage;
  if (msg.isEmpty && inviteCode.isNotEmpty) {
    msg = 'Join Agrovercity with my invite code $inviteCode';
  }
  if (msg.isEmpty) return msg;
  final hadLink = RegExp(r'https?://').hasMatch(msg);
  msg = msg.splitMapJoin(
    RegExp(r'https?://[^\s]+'),
    onMatch: (m) => fixedInviteLink(apiBase: apiBase, inviteCode: inviteCode, link: m.group(0)!),
    onNonMatch: (s) => s,
  );
  if (!hadLink) {
    msg = '$msg\n${fixedInviteLink(apiBase: apiBase, inviteCode: inviteCode, link: '')}';
  }
  return msg;
}

class _InviteEarnPageState extends State<InviteEarnPage> {
  static const Color _accent = Color(0xFF059669);

  bool _loading = true;
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _referred = [];
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _inviting = false;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final s = await ApiService.getReferralSummaryRaw();
    if (!mounted) return;
    setState(() {
      _summary = s;
      final r = s['referred'] ?? s['referredUsers'] ?? s['invites'] ?? s['recentInvites'];
      _referred = r is List ? List<Map<String, dynamic>>.from(r.whereType<Map>()) : [];
      _loading = false;
    });
  }

  String get _inviteCode => strOf(_summary, ['inviteCode', 'code', 'referralCode']);

  /// 2026-12-24: the server used to hardcode `https://agrovercity.in/r/…` —
  /// a domain that was never registered (NXDOMAIN), so every shared invite
  /// opened to "site can't be reached". The backend now emits an
  /// env-configured link, and the app additionally rewrites any dead-domain
  /// link to the reachable website's /register?ref= (same host as the API,
  /// port 5173 — verified live 2026-12-25). 2026-12-25: the rewrite is
  /// domain-agnostic (any non-API host is replaced) and the shared message
  /// always carries a working link (appended when the server message has
  /// none). Referral auto-attribution additionally needs the register page
  /// to read ?ref= (website TODO — gapmodule0 #64); the code always stays
  /// visible in the message text.
  String _fixLink(String link) => fixedInviteLink(
      apiBase: ApiService.baseUrl, inviteCode: _inviteCode, link: link);

  String get _shareMessage => fixedInviteMessage(
        apiBase: ApiService.baseUrl,
        inviteCode: _inviteCode,
        serverMessage: strOf(_summary, ['shareMessage'], ''),
      );

  Future<void> _copyCode() async {
    if (_inviteCode.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _inviteCode));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  /// Share the ready-made invite message on WhatsApp (the server supplies
  /// shareMessage/shareLink pre-filled). Falls back to copying the message.
  Future<void> _shareWhatsApp() async {
    final message = _shareMessage;
    if (message.isEmpty) return;
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(message)}');
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        await Clipboard.setData(ClipboardData(text: message));
        if (mounted) {
          farmerToast(
            context,
            trLang(widget.lang, 'WhatsApp did not open — invite message copied instead.',
                'WhatsApp नहीं खुला — आमंत्रण संदेश कॉपी किया गया।', 'WhatsApp उघडला नाही — आमंत्रण संदेश कॉपी झाला.'),
            const Color(0xFF059669),
          );
        }
      }
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: message));
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Invite message copied — paste it anywhere to share.',
              'आमंत्रण संदेश कॉपी हुआ — साझा करने के लिए कहीं भी पेस्ट करें।', 'आमंत्रण संदेश कॉपी झाला — शेअर करण्यासाठी कुठेही पेस्ट करा.'),
          const Color(0xFF059669),
        );
      }
    }
  }

  Future<void> _invite() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty) {
      farmerToast(
        context,
        trLang(widget.lang, "Enter the farmer's name to send an invite.",
            'आमंत्रण भेजने के लिए किसान का नाम लिखें।', 'आमंत्रण पाठवण्यासाठी शेतकऱ्याचे नाव लिहा.'),
        Colors.red.shade700,
      );
      return;
    }
    if (phone.isEmpty) {
      farmerToast(
        context,
        trLang(widget.lang, "Enter the farmer's mobile number to send an invite.",
            'आमंत्रण भेजने के लिए किसान का मोबाइल नंबर डालें।', 'आमंत्रण पाठवण्यासाठी शेतकऱ्याचा मोबाइल नंबर टाका.'),
        Colors.red.shade700,
      );
      return;
    }
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) {
      farmerToast(
        context,
        trLang(widget.lang, 'Enter a valid 10-digit mobile number.', 'सही 10 अंकों का मोबाइल नंबर डालें।', 'योग्य 10 अंकी मोबाइल नंबर टाका.'),
        Colors.red.shade700,
      );
      return;
    }
    setState(() => _inviting = true);
    try {
      // Server (InviteRequest) requires BOTH name and phone — {phone, channel}
      // failed validation before 2026-12-19.
      await ApiService.sendReferralInvite(name: name, phone: phone);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Invite sent to $phone for $name.',
              '$name ($phone) को आमंत्रण भेजा गया।',
              '$name ($phone) ला आमंत्रण पाठवले.'),
          _accent,
        );
        _nameCtrl.clear();
        _phoneCtrl.clear();
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _inviting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _summary['stats'] is Map ? Map<String, dynamic>.from(_summary['stats'] as Map) : <String, dynamic>{};
    final totalReferrals = _summary['totalReferrals'] is num
        ? _summary['totalReferrals'] as num
        : (stats['joined'] is num ? stats['joined'] as num : _referred.length);
    final coinsEarned = _summary['coinsEarned'] is num
        ? _summary['coinsEarned'] as num
        : (_summary['totalCoinsEarned'] is num
            ? _summary['totalCoinsEarned'] as num
            : (stats['totalEarnedCoins'] is num ? stats['totalEarnedCoins'] as num : 0));
    final shareLink = _fixLink(strOf(_summary, ['shareLink'], ''));

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Invite & Earn', 'आमंत्रित करें और कमाएं', 'आमंत्रित करा व कमवा'),
      subtitle: trLang(
        widget.lang,
        'Invite neighboring farmers & earn Kisan Coins',
        'पड़ोसी किसानों को आमंत्रित करें और किसान कॉइन्स कमाएं',
        'शेजारच्या शेतकऱ्यांना आमंत्रित करा व किसान कॉइन्स कमवा',
      ),
      icon: Icons.group_add_rounded,
      iconColor: const Color(0xFF673AB7),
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
                // 3 stat cards (web verbatim titles/subtitles)
                Row(
                  children: [
                    Expanded(
                        child: _stat(trLang(widget.lang, 'Total Referrals', 'कुल रेफरल', 'एकूण रेफरल'),
                            '$totalReferrals ${trLang(widget.lang, 'Farmers', 'किसान', 'शेतकरी')}',
                            trLang(widget.lang, 'Joined with your invite code', 'आपके कोड से जुड़े', 'तुमच्या कोडने जोडले'),
                            Icons.group_rounded, const Color(0xFF059669))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _stat(trLang(widget.lang, 'Coins Earned', 'कमाए कॉइन्स', 'कमावलेले कॉइन्स'),
                            '$coinsEarned',
                            coinsEarned > 0
                                ? trLang(widget.lang, '$coinsEarned coins earned from referrals', '$coinsEarned कॉइन्स रेफरल से', '$coinsEarned कॉइन्स रेफरलने')
                                : trLang(widget.lang, 'Credits when your invitees join', 'आपके आमंत्रित लोग जुड़ने पर क्रेडिट', 'तुमचे आमंत्रित लोक जोडल्यावर क्रेडिट'),
                            Icons.card_giftcard_rounded, const Color(0xFFB45309))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _stat(trLang(widget.lang, 'My Invite Code', 'मेरा कोड', 'माझा कोड'),
                            _inviteCode.isEmpty ? '—' : _inviteCode,
                            trLang(widget.lang, 'Share it with your village', 'गांव में साझा करें', 'गावात शेअर करा'),
                            Icons.share_rounded, const Color(0xFF673AB7))),
                  ],
                ),
                const SizedBox(height: 12),
                // Invite code banner (web verbatim)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF065F46), Color(0xFF134E4A)]),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trLang(widget.lang, 'Invite Neighboring Farmers & Earn Kisan Coins',
                            'पड़ोसी किसानों को आमंत्रित करें और किसान कॉइन्स कमाएं',
                            'शेजारच्या शेतकऱ्यांना आमंत्रित करा व किसान कॉइन्स कमवा'),
                        style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        trLang(
                          widget.lang,
                          'Share your unique invite code. When they join Agrovercity with your code or download the app, both of you receive bonus Kisan Coins!',
                          'अपना यूनीक कोड साझा करें। जब वे आपके कोड से Agrovercity जुड़ें या ऐप डाउनलोड करें, दोनों को बोनस किसान कॉइन्स मिलेंगे!',
                          'तुमचा युनिक कोड शेअर करा. ते तुमच्या कोडने Agrovercity ला जॉइन करतील किंवा ॲप डाउनलोड करतील तेव्हा दोघांनाही बोनस किसान कॉइन्स मिळतील!',
                        ),
                        style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFFA7F3D0)),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _inviteCode.isEmpty ? 'LOADING…' : _inviteCode,
                                  style: GoogleFonts.robotoMono(
                                      fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.2),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: _inviteCode.isEmpty ? null : _shareWhatsApp,
                            icon: const Icon(Icons.chat_rounded, size: 14),
                            label: Text(trLang(widget.lang, 'WhatsApp', 'WhatsApp', 'WhatsApp')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF25D366),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          ElevatedButton.icon(
                            onPressed: _inviteCode.isEmpty ? null : _copyCode,
                            icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded, size: 14),
                            label: Text(_copied
                                ? trLang(widget.lang, 'Copied', 'कॉपी हुआ', 'कॉपी झाले')
                                : trLang(widget.lang, 'Copy', 'कॉपी', 'कॉपी')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF10B981),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Direct invite form (web verbatim)
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(trLang(widget.lang, 'Send Direct Invite', 'सीधा आमंत्रण भेजें', 'थेट आमंत्रण पाठवा'),
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _nameCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: farmerInputDeco(
                          trLang(widget.lang, "Farmer's name *", 'किसान का नाम *', 'शेतकऱ्याचे नाव *'),
                          icon: Icons.person_rounded,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        onChanged: (_) => setState(() {}),
                        decoration: farmerInputDeco(
                          trLang(widget.lang, "Farmer's mobile number (+91…)", 'किसान का मोबाइल नंबर (+91…)', 'शेतकऱ्याचा मोबाइल नंबर (+91…)'),
                          icon: Icons.phone_rounded,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              trLang(
                                widget.lang,
                                'The invite is recorded against your referral code — you both earn bonus coins when they join or download the app.',
                                'आमंत्रण आपके रेफरल कोड से जुड़ता है — जुड़ने या ऐप डाउनलोड करने पर दोनों को बोनस कॉइन्स मिलते हैं।',
                                'आमंत्रण तुमच्या रेफरल कोडशी जोडले जाते — जॉइन करताच किंवा ॲप डाउनलोड करताच दोघांनाही बोनस कॉइन्स मिळतात.',
                              ),
                              style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: (_inviting || _nameCtrl.text.trim().isEmpty || _phoneCtrl.text.trim().isEmpty)
                                ? null
                                : _invite,
                            icon: const Icon(Icons.send_rounded, size: 14),
                            label: Text(_inviting
                                ? trLang(widget.lang, 'Sending…', 'भेजा जा रहा है…', 'पाठवत आहे…')
                                : trLang(widget.lang, 'Send Invite', 'आमंत्रण भेजें', 'आमंत्रण पाठवा')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                      if (shareLink.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () async {
                                  try {
                                    await launchUrl(Uri.parse(shareLink),
                                        mode: LaunchMode.externalApplication);
                                  } catch (_) {}
                                },
                                child: Text(
                                  shareLink,
                                  style: GoogleFonts.robotoMono(
                                      fontSize: 9.5,
                                      color: const Color(0xFF0369A1),
                                      decoration: TextDecoration.underline),
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                await Clipboard.setData(ClipboardData(text: shareLink));
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(trLang(widget.lang, 'Share link copied.', 'शेयर लिंक कॉपी हुई।', 'शेअर लिंक कॉपी झाली.')),
                                    backgroundColor: const Color(0xFF059669),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                              child: const Icon(Icons.copy_rounded, size: 15, color: Color(0xFF0369A1)),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Referred farmers list (web verbatim)
                farmerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${trLang(widget.lang, 'Referred Farmers', 'रेफर किए किसान', 'रेफर केलेले शेतकरी')} (${_referred.length})',
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 8),
                      if (_referred.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            trLang(
                              widget.lang,
                              'No referrals yet. People who join with your code will appear here with their joining status.',
                              'अभी कोई रेफरल नहीं। आपके कोड से जुड़ने वाले यहां अपनी जुड़ने की स्थिति के साथ दिखेंगे।',
                              'अजून रेफरल नाहीत. तुमच्या कोडने जोडलेले लोक येथे जॉइनिंग स्थितीसह दिसतील.',
                            ),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ..._referred.map((u) {
                          // Server statuses are invited / joined only — the
                          // old "7/12 verification" state does not exist.
                          final joined = u['joinedAt'] != null ||
                              u['verified'] == true ||
                              strOf(u, ['status']) == 'joined';
                          final joinedAt = strOf(u, ['joinedAt']);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              border: Border.all(color: const Color(0xFFF1F5F9)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(strOf(u, ['name', 'phone'], trLang(widget.lang, 'Farmer', 'किसान', 'शेतकरी')),
                                          style: GoogleFonts.inter(
                                              fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                                      Text(
                                        joined && joinedAt.isNotEmpty
                                            ? '${trLang(widget.lang, 'Joined', 'जुड़े', 'जोडले')} $joinedAt'
                                            : '${trLang(widget.lang, 'Invited', 'आमंत्रित', 'आमंत्रित')} ${strOf(u, ['invitedAt', 'createdAt'])}',
                                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                      ),
                                    ],
                                  ),
                                ),
                                farmerStatusChip(
                                  joined
                                      ? trLang(widget.lang, 'Joined', 'जुड़े', 'जोडले')
                                      : trLang(widget.lang, 'Awaiting joining', 'जुड़ने की प्रतीक्षा', 'जॉइनची प्रतीक्षा'),
                                  joined ? const Color(0xFF059669) : const Color(0xFFB45309),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _stat(String title, String value, String subtitle, IconData icon, Color color) {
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
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 6),
          Text(title.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 8, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A))),
          ),
          Text(subtitle,
              style: GoogleFonts.inter(fontSize: 8.5, color: const Color(0xFF64748B)),
              maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
