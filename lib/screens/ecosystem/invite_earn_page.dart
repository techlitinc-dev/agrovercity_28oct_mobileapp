// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Invite & Earn
// Web parity: /farmer/referrals (ReferralsView.tsx) — stat cards, invite
// code banner, direct invite (whatsapp/sms), referred farmers list.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class InviteEarnPage extends StatefulWidget {
  final String lang;
  const InviteEarnPage({super.key, this.lang = 'en'});

  @override
  State<InviteEarnPage> createState() => _InviteEarnPageState();
}

class _InviteEarnPageState extends State<InviteEarnPage> {
  static const Color _accent = Color(0xFF059669);

  bool _loading = true;
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _referred = [];
  final _phoneCtrl = TextEditingController();
  String _channel = 'whatsapp';
  bool _inviting = false;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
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

  Future<void> _copyCode() async {
    if (_inviteCode.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _inviteCode));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _invite() async {
    final phone = _phoneCtrl.text.trim();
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
      await ApiService.sendReferralInvite(phone: phone, channel: _channel);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Invite sent to $phone via ${_channel.toUpperCase()}.',
              '$phone को ${_channel.toUpperCase()} से आमंत्रण भेजा गया।',
              '$phone ला ${_channel.toUpperCase()} ने आमंत्रण पाठवले.'),
          _accent,
        );
        _phoneCtrl.clear();
      }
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
    final shareLink = strOf(_summary, ['shareLink'],
        _inviteCode.isNotEmpty ? 'https://agrovercity.in/r/$_inviteCode' : '');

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
                            trLang(widget.lang, '50 coins per verified joining', 'प्रति सत्यापित जॉइन 50 कॉइन्स', 'प्रति सत्यापित जॉइन 50 कॉइन्स'),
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
                        trLang(widget.lang, 'Invite Neighboring Farmers & Earn 50 Coins',
                            'पड़ोसी किसानों को आमंत्रित करें और 50 कॉइन्स पाएं',
                            'शेजारच्या शेतकऱ्यांना आमंत्रित करा व 50 कॉइन्स मिळवा'),
                        style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        trLang(
                          widget.lang,
                          'Share your unique invite code. When they register their 7/12 land record, both of you receive 50 bonus Kisan Coins!',
                          'अपना यूनीक कोड साझा करें। जब वे अपना 7/12 रिकॉर्ड रजिस्टर करेंगे, दोनों को 50 बोनस किसान कॉइन्स मिलेंगे!',
                          'तुमचा युनिक कोड शेअर करा. ते त्यांचा 7/12 उतारा नोंदवतील तेव्हा दोघांनाही 50 बोनस किसान कॉइन्स मिळतील!',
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
                              child: Text(
                                _inviteCode.isEmpty ? 'LOADING…' : _inviteCode,
                                style: GoogleFonts.robotoMono(
                                    fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.2),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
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
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: farmerInputDeco(
                          trLang(widget.lang, "Farmer's mobile number (+91…)", 'किसान का मोबाइल नंबर (+91…)', 'शेतकऱ्याचा मोबाइल नंबर (+91…)'),
                          icon: Icons.phone_rounded,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (final ch in ['whatsapp', 'sms'])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () => setState(() => _channel = ch),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: _channel == ch ? _accent : Colors.white,
                                    border: Border.all(
                                        color: _channel == ch ? _accent : const Color(0xFFE2E8F0)),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    ch.toUpperCase(),
                                    style: GoogleFonts.inter(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: _channel == ch ? Colors.white : const Color(0xFF64748B)),
                                  ),
                                ),
                              ),
                            ),
                          const Spacer(),
                          ElevatedButton.icon(
                            onPressed: _inviting ? null : _invite,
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
                        Text(
                          '${trLang(widget.lang, 'Share link', 'शेयर लिंक', 'शेअर लिंक')}: $shareLink',
                          style: GoogleFonts.robotoMono(fontSize: 9.5, color: const Color(0xFF94A3B8)),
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
                              'No referrals yet. Your joined farmers will appear here with their verification status.',
                              'अभी कोई रेफरल नहीं। आपके जुड़े किसान यहां अपनी सत्यापन स्थिति के साथ दिखेंगे।',
                              'अजून रेफरल नाहीत. तुमचे जोडलेले शेतकरी येथे पडताळणी स्थितीसह दिसतील.',
                            ),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                          ),
                        )
                      else
                        ..._referred.map((u) {
                          final verified = u['verified'] == true || strOf(u, ['status']) == 'verified';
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
                                        '${trLang(widget.lang, 'Joined', 'जुड़े', 'जोडले')} ${strOf(u, ['joinedAt', 'createdAt'])}',
                                        style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                                      ),
                                    ],
                                  ),
                                ),
                                farmerStatusChip(
                                  verified
                                      ? trLang(widget.lang, 'Coins Credited', 'कॉइन्स मिले', 'कॉइन्स जमा')
                                      : trLang(widget.lang, 'Awaiting 7/12 verification', '7/12 सत्यापन बाकी', '7/12 पडताळणी बाकी'),
                                  verified ? const Color(0xFF059669) : const Color(0xFFB45309),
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
          Text(value,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(subtitle,
              style: GoogleFonts.inter(fontSize: 8.5, color: const Color(0xFF64748B)),
              maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
