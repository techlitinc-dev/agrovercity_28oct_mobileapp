// ==========================================================================
// AGRI VYAPARI PAGE (docs/07) — Post Requirement
// Web parity: /vyapari/post-requirement — demands manager: my buying
// requirements + the public requirements board with Respond.
// API: GET|POST /v1/broker/buyer-requirements (commodity, quantityQuintals,
// targetRate required — 422-verified), .../{id}/respond (V11-V12).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../farmer/farmer_page_common.dart';

class PostRequirementPage extends StatefulWidget {
  final String lang;
  const PostRequirementPage({super.key, this.lang = 'en'});

  @override
  State<PostRequirementPage> createState() => _PostRequirementPageState();
}

class _PostRequirementPageState extends State<PostRequirementPage> {
  static const Color _accent = Color(0xFFF57C00);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _mine = [];
  List<Map<String, dynamic>> _board = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getBuyerRequirements(),
      StorageService.getUser(),
    ]);
    if (!mounted) return;
    setState(() {
      final all = results[0] as List<Map<String, dynamic>>;
      final me = results[1] as UserModel?;
      // "Mine" = the server-side buyerId matches my account (the board
      // endpoint returns every open requirement; there is no mine flag).
      _mine = all
          .where((r) =>
              r['mine'] == true ||
              r['isMine'] == true ||
              (me != null && strOf(r, ['buyerId', 'buyer_id']) == me.id))
          .toList();
      _board = all;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          farmerTabPills(
            tabs: [
              trLang(widget.lang, 'My Requirements', 'मेरी मांगें', 'माझ्या मागण्या'),
              trLang(widget.lang, 'Market Board', 'मार्केट बोर्ड', 'मार्केट बोर्ड'),
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : _tab == 0 ? _buildMine() : _buildBoard(),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              backgroundColor: _accent,
              icon: const Icon(Icons.add_rounded, color: Colors.white),
              label: Text(
                trLang(widget.lang, 'Post Requirement', 'मांग पोस्ट करें', 'मागणी पोस्ट करा'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              onPressed: _showCreateDialog,
            )
          : null,
    );
  }

  Widget _buildHeader() {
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
                child: const Icon(Icons.post_add_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Post Requirement', 'मांग पोस्ट करें', 'मागणी पोस्ट करा'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Buying demands & the board', 'खरीद मांगें व बोर्ड',
                          'खरेदी मागण्या व बोर्ड'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: Color(0xFF00E676), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text('Live',
                        style: GoogleFonts.inter(
                            fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reqCard(Map<String, dynamic> r, {required bool board}) {
    final id = strOf(r, ['id', 'requirementId']);
    final commodity = strOf(r, ['commodity', 'crop'], '—');
    final qty = numOf(r, ['quantityQuintals', 'quantity']);
    final rate = numOf(r, ['targetRate', 'rate']);
    final location = strOf(r, ['location', 'village', 'district']);
    final notes = strOf(r, ['notes']);
    final status = strOf(r, ['status'], 'open').toLowerCase();

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$commodity${qty != null ? ' · ${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)} q' : ''}',
                  style: GoogleFonts.inter(
                      fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              farmerStatusChip(status, status == 'open' ? const Color(0xFF047857) : const Color(0xFF64748B)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (rate != null) _chip(Icons.currency_rupee_rounded, '${trLang(widget.lang, 'Target', 'लक्ष्य', 'लक्ष्य')} ₹${rate.round()}/q'),
              if (location.isNotEmpty) _chip(Icons.place_outlined, location),
            ],
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(notes,
                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ],
          if (board && status == 'open') ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                ),
                onPressed: _busyId == id ? null : () => _showRespondDialog(id, commodity),
                child: Text(
                  trLang(widget.lang, 'Respond', 'प्रतिक्रिया', 'प्रतिसाद'),
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _accent),
          const SizedBox(width: 4),
          Text(text,
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF7C4A03))),
        ],
      ),
    );
  }

  Widget _buildMine() {
    if (_mine.isEmpty) {
      return farmerEmptyState(
        Icons.post_add_rounded,
        trLang(widget.lang, 'No requirements posted', 'कोई मांग पोस्ट नहीं', 'कोणतीही मागणी पोस्ट नाही'),
        trLang(
          widget.lang,
          'Post what you want to buy — sellers respond with matching produce.',
          'अपनी खरीद मांग पोस्ट करें — विक्रेता मेल खाता माल भेजेंगे।',
          'तुमची खरेदी मागणी पोस्ट करा — विक्रेते जुळणारा माल पाठवतील.',
        ),
        _accent,
      );
    }
    return Column(children: [for (final r in _mine) _reqCard(r, board: false)]);
  }

  Widget _buildBoard() {
    if (_board.isEmpty) {
      return farmerEmptyState(
        Icons.dashboard_outlined,
        trLang(widget.lang, 'Board is empty', 'बोर्ड खाली है', 'बोर्ड रिकामा आहे'),
        trLang(widget.lang, 'Open buying demands will appear here.',
            'खुली खरीद मांगें यहाँ दिखेंगी।', 'उघड्या खरेदी मागण्या येथे दिसतील.'),
        _accent,
      );
    }
    return Column(children: [for (final r in _board) _reqCard(r, board: true)]);
  }

  void _showCreateDialog() {
    final commodityCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final rateCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Post buying requirement', 'खरीद मांग पोस्ट करें', 'खरेदी मागणी पोस्ट करा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: commodityCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Commodity *', 'माल *', 'माल *'),
                    icon: Icons.spa_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Quantity (quintals) *', 'मात्रा (क्विं.) *', 'प्रमाण (क्विं.) *'),
                    icon: Icons.scale_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: rateCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Target rate (₹/q) *', 'लक्ष्य भाव (₹/क्विं.) *', 'लक्ष्य भाव (₹/क्विं.) *'),
                    icon: Icons.currency_rupee_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Location (optional)', 'स्थान (वैकल्पिक)', 'ठिकाण (ऐच्छिक)'),
                    icon: Icons.place_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Notes (optional)', 'टिप्पणी (वैकल्पिक)', 'टीप (ऐच्छिक)'),
                    hint: trLang(widget.lang, 'Grade, packing, delivery window…', 'ग्रेड, पैकिंग, डिलीवरी…', 'ग्रेड, पॅकिंग, डिलिव्हरी…'),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
              ],
            ),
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
                      final qty = num.tryParse(qtyCtrl.text.trim());
                      final rate = num.tryParse(rateCtrl.text.trim());
                      if (commodityCtrl.text.trim().isEmpty || qty == null || qty <= 0 || rate == null || rate <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Commodity, quantity and target rate are required.',
                            'माल, मात्रा व लक्ष्य भाव आवश्यक हैं।', 'माल, प्रमाण व लक्ष्य भाव आवश्यक आहे.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'commodity': commodityCtrl.text.trim(),
                          'quantityQuintals': qty,
                          'targetRate': rate,
                        };
                        if (locationCtrl.text.trim().isNotEmpty) payload['location'] = locationCtrl.text.trim();
                        if (notesCtrl.text.trim().isNotEmpty) payload['notes'] = notesCtrl.text.trim();
                        await ApiService.postBuyerRequirement(payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Requirement posted.', 'मांग पोस्ट हुई।', 'मागणी पोस्ट झाली.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Post', 'पोस्ट', 'पोस्ट')),
            ),
          ],
        ),
      ),
    );
  }

  void _showRespondDialog(String requirementId, String commodity) {
    final priceCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Respond to $commodity', '$commodity पर प्रतिक्रिया', '$commodity ला प्रतिसाद'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Your rate (₹/q)', 'आपका भाव (₹/क्विं.)', 'तुमचा भाव (₹/क्विं.)'),
                  icon: Icons.currency_rupee_rounded,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                decoration: farmerInputDeco(trLang(widget.lang, 'Notes (optional)', 'टिप्पणी (वैकल्पिक)', 'टीप (ऐच्छिक)')),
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
                      final price = num.tryParse(priceCtrl.text.trim());
                      if (price == null || price <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter your rate.', 'अपना भाव दर्ज करें।', 'तुमचा भाव टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{'offeredRate': price};
                        if (notesCtrl.text.trim().isNotEmpty) payload['notes'] = notesCtrl.text.trim();
                        await ApiService.respondToBuyerRequirement(requirementId, payload);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Response sent.', 'प्रतिक्रिया भेजी गई।', 'प्रतिसाद पाठवला.'),
                            _accent,
                          );
                        }
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Send', 'भेजें', 'पाठवा')),
            ),
          ],
        ),
      ),
    );
  }
}
