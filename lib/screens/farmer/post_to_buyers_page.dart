// ==========================================================================
// FARMER PAGE (docs/02 extras) — Post to Buyers
// Web parity: /farmer/post-to-buyers (PostToBuyersView — direct lot posts)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

class PostToBuyersPage extends StatefulWidget {
  final String lang;
  const PostToBuyersPage({super.key, this.lang = 'en'});

  @override
  State<PostToBuyersPage> createState() => _PostToBuyersPageState();
}

class _PostToBuyersPageState extends State<PostToBuyersPage> {
  static const Color _accent = Color(0xFFC2410C);

  bool _loading = true;
  List<Map<String, dynamic>> _posts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final lots = await ApiService.getSellProduceLots();
    if (mounted) {
      setState(() {
        _posts = lots;
        _loading = false;
      });
    }
  }

  void _showPostDialog() {
    final cropCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final rateCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var posting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  trLang(widget.lang, 'Post to Buyers', 'खरीदारों को पोस्ट करें', 'खरेदीदारांना पोस्ट करा'),
                  style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 4),
                Text(
                  trLang(
                    widget.lang,
                    'Your post goes directly to verified buyers & vyaparis.',
                    'आपकी पोस्ट सीधे प्रमाणित खरीदारों को जाएगी।',
                    'तुमची पोस्ट थेट प्रमाणित खरेदीदारांकडे जाईल.',
                  ),
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                TextField(controller: cropCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Produce & Variety', 'उत्पाद व किस्म', 'शेतमाल व वाण'))),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Quantity (Qtl)', 'मात्रा (क्विंटल)', 'प्रमाण (क्विंटल)')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: TextInputType.number,
                        decoration: farmerInputDeco(trLang(widget.lang, 'Expected ₹/Qtl', 'अपेक्षित ₹/क्विंटल', 'अपेक्षित ₹/क्विंटल')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: locationCtrl, decoration: farmerInputDeco(trLang(widget.lang, 'Pickup Location', 'पिकअप स्थान', 'पिकअप ठिकाण'))),
                const SizedBox(height: 10),
                TextField(controller: noteCtrl, maxLines: 2, decoration: farmerInputDeco(trLang(widget.lang, 'Note to Buyers (optional)', 'खरीदारों के लिए नोट', 'खरेदीदारांसाठी नोट'))),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: posting
                      ? null
                      : () async {
                          if (cropCtrl.text.trim().isEmpty) return;
                          setSheet(() => posting = true);
                          await ApiService.createSellProduceLot({
                            'crop': cropCtrl.text.trim(),
                            'variety': 'Direct Buyer Post',
                            'quantityQuintals': double.tryParse(qtyCtrl.text) ?? 10,
                            'expectedRate': int.tryParse(rateCtrl.text) ?? 0,
                            'village': locationCtrl.text.trim(),
                            'grade': 'Farm Fresh',
                          });
                          await _load();
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            farmerToast(
                              context,
                              trLang(widget.lang, 'Posted! Verified buyers notified.', 'पोस्ट हुई! खरीदारों को सूचना भेजी गई।', 'पोस्ट झाली! खरेदीदारांना सूचना पाठवली.'),
                              _accent,
                            );
                          }
                        },
                  icon: posting
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.campaign_rounded, size: 16),
                  label: Text(trLang(widget.lang, 'Publish Post', 'पोस्ट प्रकाशित करें', 'पोस्ट प्रकाशित करा')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    textStyle: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Post to Buyers (सीधी बिक्री)', 'खरीदारों को सीधे बेचें', 'खरेदीदारांना थेट विक्री'),
      subtitle: trLang(
        widget.lang,
        'Broadcast your produce directly to verified buyers',
        'अपनी फसल सीधे प्रमाणित खरीदारों तक पहुंचाएं',
        'तुमचे शेतमाल थेट प्रमाणित खरेदीदारांपर्यंत पोहोचवा',
      ),
      icon: Icons.campaign_rounded,
      iconColor: _accent,
      child: _loading
          ? const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator(color: _accent)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _showPostDialog,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(trLang(widget.lang, 'Create New Post', 'नई पोस्ट बनाएं', 'नवीन पोस्ट करा')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '${_posts.length} ${trLang(widget.lang, 'Live Posts', 'लाइव पोस्ट', 'लाइव्ह पोस्ट')}',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                if (_posts.isEmpty)
                  farmerEmptyState(
                    Icons.campaign_rounded,
                    trLang(widget.lang, 'No posts yet', 'अभी कोई पोस्ट नहीं', 'अजून पोस्ट नाही'),
                    trLang(
                      widget.lang,
                      'Post your produce — verified buyers & vyaparis see it instantly.',
                      'अपनी फसल पोस्ट करें — प्रमाणित खरीदार तुरंत देखेंगे।',
                      'तुमचे शेतमाल पोस्ट करा — खरेदीदार लगेच पाहतील.',
                    ),
                    _accent,
                  )
                else
                  ..._posts.map((p) {
                    return farmerCard(
                      borderColor: const Color(0xFFFED7AA),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFEDD5),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(Icons.inventory_2_rounded, color: _accent, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strOf(p, ['crop', 'commodity'], 'Produce'),
                                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                                ),
                                Text(
                                  [
                                    strOf(p, ['quantity'], '${p['quantityQuintals'] ?? ''} Qtl'),
                                    strOf(p, ['expectedRate']),
                                    strOf(p, ['village']),
                                  ].where((e) => e.isNotEmpty).join(' • '),
                                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          farmerStatusChip(
                            strOf(p, ['status'], 'Live'),
                            const Color(0xFF15803D),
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
