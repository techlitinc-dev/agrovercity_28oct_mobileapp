// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Coins & Rewards
// Web parity: /community/coins (KisanCoinsView.tsx) — 3 stat cards + tabs
// Wallet & Ledger / Rewards Store / Invite & Earn / Leaderboard.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class CoinsRewardsPage extends StatefulWidget {
  final String lang;
  const CoinsRewardsPage({super.key, this.lang = 'en'});

  @override
  State<CoinsRewardsPage> createState() => _CoinsRewardsPageState();
}

class _CoinsRewardsPageState extends State<CoinsRewardsPage> {
  static const Color _accent = Color(0xFFF59E0B);

  int _tab = 0; // overview / rewards / referrals / leaderboard
  bool _loading = true;
  Map<String, dynamic> _status = {};
  List<Map<String, dynamic>> _ledger = [];
  List<Map<String, dynamic>> _rewards = [];
  List<Map<String, dynamic>> _leaderboard = [];
  Map<String, dynamic> _referral = {};
  String? _myName;
  final _inviteNameCtrl = TextEditingController();
  final _invitePhoneCtrl = TextEditingController();
  bool _copied = false;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _inviteNameCtrl.dispose();
    _invitePhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getGamificationStatusRaw(),
      ApiService.getGamificationLedger(),
      ApiService.getGamificationRewards(),
      ApiService.getGamificationLeaderboard(),
      ApiService.getReferralSummaryRaw(),
      ApiService.getUserProfile(),
    ]);
    if (!mounted) return;
    setState(() {
      _status = results[0] as Map<String, dynamic>;
      _ledger = results[1] as List<Map<String, dynamic>>;
      _rewards = results[2] as List<Map<String, dynamic>>;
      _leaderboard = results[3] as List<Map<String, dynamic>>;
      _referral = results[4] as Map<String, dynamic>;
      _myName = (results[5] as dynamic).name as String?;
      _loading = false;
    });
  }

  num get _balance =>
      (_status['balance'] ?? _status['coins'] ?? _status['kisanCoins'] ?? _status['totalCoins'] ?? _status['agriCoins']) is num
          ? (_status['balance'] ?? _status['coins'] ?? _status['kisanCoins'] ?? _status['totalCoins'] ?? _status['agriCoins']) as num
          : 0;

  String get _referralCode =>
      strOf(_referral, ['code', 'referralCode', 'inviteCode'], '—');

  num _rewardCost(Map<String, dynamic> r) =>
      r['coinsCost'] is num ? r['coinsCost'] as num : (r['cost'] is num ? r['cost'] as num : (r['coins'] is num ? r['coins'] as num : 0));

  /// Only rewards the server marks available render (2026-12-19 user
  /// decision): the seeded catalog rows are static server data (all
  /// available:false) with no delete API — docs/gapmodule0.md #31.
  List<Map<String, dynamic>> get _availableRewards =>
      _rewards.where((r) => r['available'] == true).toList();

  Future<void> _redeem(Map<String, dynamic> r) async {
    final title = strOf(r, ['title', 'name'], trLang(widget.lang, 'Reward', 'इनाम', 'बक्षीस'));
    final cost = _rewardCost(r);
    final rewardType = strOf(r, ['type', 'rewardType']);
    setState(() => _busyId = rewardType.isNotEmpty ? rewardType : title);
    try {
      // Server (RedeemRequest) requires {rewardType, coins} — the old
      // {rewardId} payload failed validation before 2026-12-19.
      await ApiService.redeemGamificationReward(
          rewardType: rewardType, coins: cost.round());
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, '"$title" redeemed for $cost coins. It will appear in your vouchers.',
              '"$title" $cost कॉइन्स में रिडीम हुआ। यह आपके वाउचर में दिखेगा।',
              '"$title" $cost कॉइन्समध्ये रिडीम झाले. ते तुमच्या व्हाउचरमध्ये दिसेल.'),
          const Color(0xFF059669),
        );
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _invite() async {
    final name = _inviteNameCtrl.text.trim();
    final phone = _invitePhoneCtrl.text.trim();
    if (name.isEmpty) {
      farmerToast(
        context,
        trLang(widget.lang, "Enter the farmer's name to send an invite.",
            'आमंत्रण भेजने के लिए किसान का नाम लिखें।', 'आमंत्रण पाठवण्यासाठी शेतकऱ्याचे नाव लिहा.'),
        Colors.red.shade700,
      );
      return;
    }
    if (phone.length != 10) {
      farmerToast(
        context,
        trLang(widget.lang, 'Enter a valid 10-digit mobile number.', 'सही 10 अंकों का मोबाइल नंबर डालें।', 'योग्य 10 अंकी मोबाइल नंबर टाका.'),
        Colors.red.shade700,
      );
      return;
    }
    setState(() => _busyId = 'invite');
    try {
      await ApiService.sendReferralInvite(name: name, phone: phone);
      if (mounted) {
        farmerToast(
          context,
          trLang(widget.lang, 'Invite sent to +91 $phone.',
              '+91 $phone को आमंत्रण भेजा गया।',
              '+91 $phone ला आमंत्रण पाठवले.'),
          const Color(0xFF059669),
        );
        _inviteNameCtrl.clear();
        _invitePhoneCtrl.clear();
      }
      final ref = await ApiService.getReferralSummaryRaw();
      if (mounted) setState(() => _referral = ref);
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final referralCount = _referral['totalReferrals'] is num
        ? _referral['totalReferrals'] as num
        : (_referral['stats'] is Map && (_referral['stats'] as Map)['joined'] is num
            ? (_referral['stats'] as Map)['joined'] as num
            : 0);
    final coinsEarned = _referral['coinsEarned'] is num
        ? _referral['coinsEarned'] as num
        : (_referral['stats'] is Map && (_referral['stats'] as Map)['totalEarnedCoins'] is num
            ? (_referral['stats'] as Map)['totalEarnedCoins'] as num
            : 0);

    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Coins & Rewards', 'कॉइन्स और रिवॉर्ड', 'कॉइन्स व रिवॉर्ड'),
      subtitle: trLang(
        widget.lang,
        'Kisan Coins wallet, rewards store & leaderboard',
        'किसान कॉइन्स वॉलेट, रिवॉर्ड स्टोर और लीडरबोर्ड',
        'किसान कॉइन्स वॉलेट, रिवॉर्ड स्टोअर व लीडरबोर्ड',
      ),
      icon: Icons.currency_rupee_rounded,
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
                Row(
                  children: [
                    Expanded(
                        child: _stat(
                            trLang(widget.lang, 'Current Balance', 'वर्तमान बैलेंस', 'सध्याची शिल्लक'),
                            '${_balance.toInt()} ${trLang(widget.lang, 'Coins', 'कॉइन्स', 'कॉइन्स')}',
                            trLang(widget.lang, 'Redeemable across the platform', 'पूरे प्लेटफ़ॉर्म पर रिडीम करें', 'संपूर्ण प्लॅटफॉर्मवर रिडीम करा'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _stat(
                            trLang(widget.lang, 'Successful Referrals', 'सफल रेफरल', 'यशस्वी रेफरल'),
                            '$referralCount ${trLang(widget.lang, 'Farmers', 'किसान', 'शेतकरी')}',
                            coinsEarned > 0
                                ? trLang(widget.lang, '$coinsEarned coins earned from referrals', '$coinsEarned कॉइन्स रेफरल से', '$coinsEarned कॉइन्स रेफरलने')
                                : trLang(widget.lang, 'Credits when your invitees join', 'आपके आमंत्रित लोग जुड़ने पर क्रेडिट', 'तुमचे आमंत्रित लोक जोडल्यावर क्रेडिट'))),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (i, label) in [
                        (0, trLang(widget.lang, 'Wallet & Ledger', 'वॉलेट और लेज़र', 'वॉलेट व लेजर')),
                        (1, trLang(widget.lang, 'Rewards Store', 'रिवॉर्ड स्टोर', 'रिवॉर्ड स्टोअर')),
                        (2, trLang(widget.lang, 'Invite & Earn', 'आमंत्रित करें और कमाएं', 'आमंत्रित करा व कमवा')),
                        (3, trLang(widget.lang, 'Leaderboard', 'लीडरबोर्ड', 'लीडरबोर्ड')),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GestureDetector(
                            onTap: () => setState(() => _tab = i),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                              decoration: BoxDecoration(
                                color: _tab == i ? _accent : Colors.white,
                                border: Border.all(color: _tab == i ? _accent : const Color(0xFFE2E8F0)),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(label,
                                  style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: _tab == i ? Colors.white : const Color(0xFF64748B))),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_tab == 0) _ledgerTab(),
                if (_tab == 1) _rewardsTab(),
                if (_tab == 2) _referralsTab(),
                if (_tab == 3) _leaderboardTab(),
              ],
            ),
    );
  }

  Widget _stat(String title, String value, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFFDE68A)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.currency_rupee_rounded, size: 15, color: _accent),
          const SizedBox(height: 5),
          Text(title.toUpperCase(),
              style: GoogleFonts.inter(fontSize: 7.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8)),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(value,
              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w900, color: const Color(0xFF0F172A)),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          if (subtitle.isNotEmpty)
            Text(subtitle,
                style: GoogleFonts.inter(fontSize: 8, color: const Color(0xFF64748B)),
                maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  // 1. Wallet & Ledger
  Widget _ledgerTab() {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.receipt_long_rounded, size: 15, color: Color(0xFF94A3B8)),
            const SizedBox(width: 6),
            Text(trLang(widget.lang, 'Coin Ledger', 'कॉइन लेज़र', 'कॉइन लेजर'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          ]),
          const SizedBox(height: 8),
          if (_ledger.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                trLang(
                  widget.lang,
                  'No coin movements yet — sell produce or refer a farmer to earn.',
                  'अभी कोई कॉइन आवंटन नहीं — उत्पाद बेचें या किसान को रेफर करके कमाएं।',
                  'अजून कॉइन हालचाल नाही — उत्पादन विका किंवा शेतकऱ्याला रेफर करून कमवा.',
                ),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
              ),
            )
          else
            ..._ledger.take(20).map((e) {
              final amount = e['amount'] is num
                  ? e['amount'] as num
                  : (e['coins'] is num ? e['coins'] as num : (e['delta'] is num ? e['delta'] as num : 0));
              final positive = amount >= 0;
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strOf(e, ['reason', 'description', 'narration', 'type'],
                                trLang(widget.lang, 'Coin movement', 'कॉइन आवंटन', 'कॉइन हालचाल')),
                            style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
                          ),
                          Text(
                            strOf(e, ['createdAt', 'date', 'timestamp'], '—').replaceAll('T', ' ').split('.').first,
                            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${positive ? '+' : ''}$amount',
                      style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: positive ? const Color(0xFF047857) : const Color(0xFFE11D48)),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // 2. Rewards Store — only server-available rewards render; the seeded
  // static catalog rows (available:false) stay hidden (2026-12-19).
  Widget _rewardsTab() {
    final rewards = _availableRewards;
    if (rewards.isEmpty) {
      return farmerCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            trLang(widget.lang, 'Rewards catalog is being restocked — check back soon.',
                'रिवॉर्ड कैटलॉग रीस्टॉक हो रहा है — जल्द वापस देखें।',
                'रिवॉर्ड कॅटलॉग रीस्टॉक होत आहे — लवकरच पुन्हा पहा.'),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
          ),
        ),
      );
    }
    return Column(
      children: rewards.map((r) {
        final id = strOf(r, ['type', 'id', 'rewardId']);
        final cost = _rewardCost(r);
        return farmerCard(
          borderColor: const Color(0xFFFDE68A),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strOf(r, ['category', 'tag'], trLang(widget.lang, 'REWARD', 'इनाम', 'बक्षीस')).toUpperCase(),
                        style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
                    Text(strOf(r, ['title', 'name'], trLang(widget.lang, 'Reward', 'इनाम', 'बक्षीस')),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                    Text('$cost ${trLang(widget.lang, 'Kisan Coins', 'किसान कॉइन्स', 'किसान कॉइन्स')}',
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w900, color: const Color(0xFFB45309))),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: (_busyId == id || _balance < cost) ? null : () => _redeem(r),
                icon: const Icon(Icons.card_giftcard_rounded, size: 13),
                label: Text(_busyId == id
                    ? trLang(widget.lang, 'Redeeming…', 'रिडीम हो रहा है…', 'रिडीम होत आहे…')
                    : trLang(widget.lang, 'Redeem', 'रिडीम करें', 'रिडीम करा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 3. Invite & Earn (compact web parity — full page also exists standalone)
  Widget _referralsTab() {
    final referred = _referral['referred'] is List
        ? List<Map<String, dynamic>>.from((_referral['referred'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF065F46), Color(0xFF134E4A)]),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trLang(widget.lang, 'Invite Neighboring Farmers & Earn Kisan Coins',
                    'पड़ोसी किसानों को आमंत्रित करें और किसान कॉइन्स कमाएं',
                    'शेजारच्या शेतकऱ्यांना आमंत्रित करा व किसान कॉइन्स कमवा'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                trLang(
                  widget.lang,
                  'Share your unique invite code. When they join Agrovercity with your code or download the app, both of you receive bonus Kisan Coins!',
                  'अपना यूनीक कोड साझा करें। आपके कोड से जुड़ने या ऐप डाउनलोड करने पर दोनों को बोनस किसान कॉइन्स मिलेंगे!',
                  'तुमचा युनिक कोड शेअर करा. तुमच्या कोडने जॉइन करताच किंवा ॲप डाउनलोड करताच दोघांनाही बोनस किसान कॉइन्स मिळतील!',
                ),
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFA7F3D0)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(_referralCode,
                            style: GoogleFonts.robotoMono(
                                fontSize: 12.5, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.1)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _referralCode == '—'
                        ? null
                        : () async {
                            await Clipboard.setData(ClipboardData(text: _referralCode));
                            setState(() => _copied = true);
                            Future.delayed(const Duration(seconds: 2), () {
                              if (mounted) setState(() => _copied = false);
                            });
                          },
                    icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded, size: 13),
                    label: Text(_copied
                        ? trLang(widget.lang, 'Copied', 'कॉपी हुआ', 'कॉपी झाले')
                        : trLang(widget.lang, 'Copy', 'कॉपी', 'कॉपी')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                const Icon(Icons.person_add_alt_1_rounded, size: 15, color: Color(0xFF059669)),
                const SizedBox(width: 6),
                Text(trLang(widget.lang, 'Send an Invite', 'आमंत्रण भेजें', 'आमंत्रण पाठवा'),
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: _inviteNameCtrl,
                decoration: farmerInputDeco(
                    trLang(widget.lang, "Farmer's name *", 'किसान का नाम *', 'शेतकऱ्याचे नाव *')),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _invitePhoneCtrl,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      decoration: farmerInputDeco(trLang(widget.lang, '10-digit mobile number',
                          '10 अंकों का मोबाइल नंबर', '10 अंकी मोबाइल नंबर')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _busyId == 'invite' ? null : _invite,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(_busyId == 'invite'
                        ? trLang(widget.lang, 'Sending…', 'भेजा जा रहा है…', 'पाठवत आहे…')
                        : trLang(widget.lang, 'Send Invite', 'आमंत्रण भेजें', 'आमंत्रण पाठवा')),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.group_rounded, size: 15, color: Color(0xFF059669)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(trLang(widget.lang, 'Referred Farmers', 'रेफर किए किसान', 'रेफर केलेले शेतकरी'),
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  ),
                  Text('${referred.length} ${trLang(widget.lang, 'invited', 'आमंत्रित', 'आमंत्रित')}',
                      style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
                ],
              ),
              const SizedBox(height: 8),
              if (referred.isEmpty)
                Text(
                  trLang(
                    widget.lang,
                    'No invites yet — share your code or send an invite to a neighboring farmer to start earning.',
                    'अभी कोई आमंत्रण नहीं — कोड साझा करें या पड़ोसी किसान को आमंत्रण भेजें।',
                    'अजून आमंत्रणे नाहीत — कोड शेअर करा किंवा शेजारच्या शेतकऱ्याला आमंत्रण पाठवा.',
                  ),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
                )
              else
                ...referred.take(10).map((u) {
                  final joined = strOf(u, ['status']) == 'joined';
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(strOf(u, ['name'], 'Kisan'),
                                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                              Text(strOf(u, ['phone'], '—'),
                                  style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
                            ],
                          ),
                        ),
                        farmerStatusChip(
                          joined ? trLang(widget.lang, 'Joined', 'जुड़े', 'जोडले') : trLang(widget.lang, 'Invited', 'आमंत्रित', 'आमंत्रित'),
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
    );
  }

  // 4. Leaderboard
  Widget _leaderboardTab() {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.emoji_events_rounded, size: 15, color: _accent),
            const SizedBox(width: 6),
            Text(trLang(widget.lang, 'District Kisan Coins Leaderboard', 'ज़िला किसान कॉइन्स लीडरबोर्ड', 'जिल्हा किसान कॉइन्स लीडरबोर्ड'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          ]),
          const SizedBox(height: 8),
          if (_leaderboard.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                trLang(widget.lang, 'Leaderboard refreshes weekly.', 'लीडरबोर्ड साप्ताहिक रीफ्रेश होता है।', 'लीडरबोर्ड साप्ताहिक रीफ्रेश होते.'),
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8)),
              ),
            )
          else
            ..._leaderboard.take(20).toList().asMap().entries.map((entry) {
              final i = entry.key;
              final row = entry.value;
              final name = strOf(row, ['name', 'farmerName', 'userName'], 'Farmer #${i + 1}');
              final isMe = _myName != null && _myName!.isNotEmpty && name == _myName;
              final rankColor = i == 0
                  ? const Color(0xFFFBBF24)
                  : i == 1
                      ? const Color(0xFFCBD5E1)
                      : i == 2
                          ? const Color(0xFFFDBA74)
                          : const Color(0xFFF1F5F9);
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: isMe ? const Color(0xFFFFFBEB) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: const Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: rankColor, shape: BoxShape.circle),
                      child: Text(strOf(row, ['rank'], '${i + 1}'),
                          style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w900, color: const Color(0xFF334155))),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(TextSpan(children: [
                            TextSpan(
                                text: name,
                                style: GoogleFonts.inter(
                                    fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                            if (isMe)
                              TextSpan(
                                  text: '  (YOU)',
                                  style: GoogleFonts.inter(
                                      fontSize: 9, fontWeight: FontWeight.w900, color: const Color(0xFFB45309))),
                          ])),
                          Text(strOf(row, ['village', 'district'], '—'),
                              style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
                        ],
                      ),
                    ),
                    Text(
                      '${row['coins'] ?? row['balance'] ?? row['score'] ?? 0} ${trLang(widget.lang, 'coins', 'कॉइन्स', 'कॉइन्स')}',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFFB45309)),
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
