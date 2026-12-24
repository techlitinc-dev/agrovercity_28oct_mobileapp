// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Deal Detail
// Web parity: deal detail — milestones timeline (add milestone), commission
// summary, payment capture, release payout, contract & receipt views.
// API: GET /v1/broker/deals/{id}, milestones GET|POST, payment-capture,
// release-payout, contract, receipt (V14-V15).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class DealDetailPage extends StatefulWidget {
  final String dealId;
  final String lang;
  const DealDetailPage({super.key, required this.dealId, this.lang = 'en'});

  @override
  State<DealDetailPage> createState() => _DealDetailPageState();
}

class _DealDetailPageState extends State<DealDetailPage> {
  static const Color _accent = Color(0xFFF57C00);

  bool _loading = true;
  Map<String, dynamic> _deal = {};
  List<Map<String, dynamic>> _milestones = [];
  Map<String, dynamic> _contract = {};
  Map<String, dynamic> _receipt = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getVyapariDeal(widget.dealId),
      ApiService.getDealMilestones(widget.dealId),
      ApiService.getDealContract(widget.dealId),
      ApiService.getDealReceipt(widget.dealId),
    ]);
    if (!mounted) return;
    setState(() {
      _deal = results[0] as Map<String, dynamic>;
      _milestones = results[1] as List<Map<String, dynamic>>;
      _contract = results[2] as Map<String, dynamic>;
      _receipt = results[3] as Map<String, dynamic>;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final buyer = strOf(_deal, ['buyerName'], '—');
    final seller = strOf(_deal, ['sellerName'], '—');
    final commodity = strOf(_deal, ['commodity'], '—');
    final qty = numOf(_deal, ['quantityQuintals']);
    final rate = numOf(_deal, ['agreedRate', 'rate']);
    final commissionPct = numOf(_deal, ['brokerCommissionPct']);
    final status = strOf(_deal, ['status'], 'open').toLowerCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(commodity),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        farmerCard(
                          borderColor: _accent.withValues(alpha: 0.25),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _kv(trLang(widget.lang, 'Buyer', 'खरीदार', 'खरेदीदार'), buyer),
                              _kv(trLang(widget.lang, 'Seller', 'विक्रेता', 'विक्रेता'), seller),
                              if (qty != null)
                                _kv(trLang(widget.lang, 'Quantity', 'मात्रा', 'प्रमाण'),
                                    '${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} q'),
                              if (rate != null)
                                _kv(trLang(widget.lang, 'Agreed rate', 'तय भाव', 'निश्चित भाव'), '₹${rate.round()}/q'),
                              if (commissionPct != null)
                                _kv(trLang(widget.lang, 'Commission', 'कमीशन', 'कमिशन'), '${commissionPct.toStringAsFixed(commissionPct % 1 == 0 ? 0 : 1)}%'),
                              _kv(trLang(widget.lang, 'Status', 'स्थिति', 'स्थिती'), status),
                              if (rate != null && qty != null && commissionPct != null) ...[
                                const Divider(height: 16),
                                Row(
                                  children: [
                                    Text(trLang(widget.lang, 'Deal value', 'सौदा मूल्य', 'सौदा मूल्य'),
                                        style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B))),
                                    const Spacer(),
                                    Text('₹${(rate * qty).round()}',
                                        style: GoogleFonts.inter(
                                            fontSize: 16, fontWeight: FontWeight.w800, color: _accent)),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        _buildMilestones(),
                        const SizedBox(height: 8),
                        if (status != 'completed' && status != 'cancelled') ...[
                          _actionTile(
                            icon: Icons.payments_outlined,
                            label: trLang(widget.lang, 'Capture payment', 'भुगतान कैप्चर करें', 'देयक कॅप्चर करा'),
                            onTap: _busy ? null : () => _act(
                                  () => ApiService.dealPaymentCapture(widget.dealId),
                                  trLang(widget.lang, 'Payment captured.', 'भुगतान कैप्चर हुआ।', 'देयक कॅप्चर झाले.'),
                                ),
                          ),
                          _actionTile(
                            icon: Icons.account_balance_wallet_outlined,
                            label: trLang(widget.lang, 'Release payout', 'भुगतान जारी करें', 'देयक मुक्त करा'),
                            onTap: _busy ? null : () => _act(
                                  () => ApiService.dealReleasePayout(widget.dealId),
                                  trLang(widget.lang, 'Payout released.', 'भुगतान जारी हुआ।', 'देयक मुक्त झाले.'),
                                ),
                          ),
                        ],
                        if (_contract.isNotEmpty)
                          _docCard(trLang(widget.lang, 'Contract', 'अनुबंध', 'करार'), _contract),
                        if (_receipt.isNotEmpty)
                          _docCard(trLang(widget.lang, 'Receipt', 'रसीद', 'पावती'), _receipt),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(String title) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFEF6C00), Color(0xFFF57C00), Color(0xFFFB8C00)],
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
                child: const Icon(Icons.handshake_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Deal Detail', 'सौदा विवरण', 'सौदा तपशील'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      title,
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              FarmerRefreshButton(onRefresh: _load, lang: widget.lang),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(k, style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B))),
          ),
          Expanded(
            child: Text(v,
                style: GoogleFonts.inter(
                    fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
          ),
        ],
      ),
    );
  }

  Widget _buildMilestones() {
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                trLang(widget.lang, 'Milestones', 'मील के पत्थर', 'टप्पे'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _busy ? null : _showAddMilestone,
                icon: const Icon(Icons.add_rounded, size: 15),
                label: Text(trLang(widget.lang, 'Add', 'जोड़ें', 'जोडा'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          if (_milestones.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                trLang(widget.lang, 'No milestones yet — add the first step of this deal.',
                    'अभी कोई मील का पत्थर नहीं — पहला चरण जोड़ें।', 'अजून टप्पे नाहीत — पहिला टप्पा जोडा.'),
                style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
              ),
            )
          else
            for (final m in _milestones)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      m['completed'] == true || m['status'] == 'completed'
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color: m['completed'] == true || m['status'] == 'completed'
                          ? const Color(0xFF047857)
                          : _accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strOf(m, ['title', 'label', 'description'], '—'),
                        style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _actionTile({required IconData icon, required String label, required VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _accent.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: _accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label,
                      style: GoogleFonts.inter(
                          fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF7C4A03))),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: _accent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _docCard(String title, Map<String, dynamic> doc) {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
          const Divider(height: 16),
          ...doc.entries.where((e) => e.value != null && e.value.toString().isNotEmpty).take(10).map(
                (e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text(
                          e.key.replaceAll(RegExp(r'(?<!^)(?=[A-Z])'), ' '),
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          e.value is List ? (e.value as List).join(', ') : e.value.toString(),
                          style: GoogleFonts.inter(
                              fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _act(Future<void> Function() call, String successMsg) async {
    setState(() => _busy = true);
    try {
      await call();
      if (mounted) farmerToast(context, successMsg, _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showAddMilestone() {
    final titleCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Add milestone', 'मील का पत्थर जोड़ें', 'टप्पा जोडा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Milestone *', 'मील का पत्थर *', 'टप्पा *'),
                  hint: trLang(widget.lang, 'Advance payment received', 'एडवांस भुगतान मिला', 'आगाऊ देयक मिळाले'),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the milestone.', 'मील का पत्थर दर्ज करें।', 'टप्पा टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.addDealMilestone(widget.dealId, {'title': titleCtrl.text.trim()});
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Add', 'जोड़ें', 'जोडा')),
            ),
          ],
        ),
      ),
    );
  }
}
