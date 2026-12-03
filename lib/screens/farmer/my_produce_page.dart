// ==========================================================================
// FARMER PAGE (docs/02) — converted from modal sheet to dedicated page
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';

class MyProducePage extends StatefulWidget {
  final String lang;
  const MyProducePage({super.key, this.lang = 'en'});

  @override
  State<MyProducePage> createState() => _MyProducePageState();
}

class _MyProducePageState extends State<MyProducePage> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _lots = [];

  @override
  void initState() {
    super.initState();
    _loadLots();
  }

  Future<void> _loadLots() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getSellProduceLots();
    if (mounted) {
      setState(() {
        _lots = data;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  void _showCreateLotDialog() {
    final cropCtrl = TextEditingController(text: 'Nashik Red Onion (उन्हाळ कांदा)');
    final qtyCtrl = TextEditingController(text: '50');
    final rateCtrl = TextEditingController(text: '2500');
    final villageCtrl = TextEditingController(text: 'Dindori, Nashik');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          _t(en: 'List New Produce Lot', hi: 'नया फसल लॉट सूचीबद्ध करें', mr: 'नवीन शेतमाल लॉट विक्रीस नोंदवा'),
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: cropCtrl,
                decoration: InputDecoration(
                  labelText: _t(en: 'Crop & Variety', hi: 'फसल व किस्म', mr: 'शेतमाल व वाण'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t(en: 'Quantity (Quintals)', hi: 'मात्रा (क्विंटल)', mr: 'प्रमाण (क्विंटल)'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t(en: 'Expected Base Rate (₹/Qtl)', hi: 'अपेक्षित भाव (₹/क्विंटल)', mr: 'अपेक्षित मूळ भाव (₹/क्विंटल)'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: villageCtrl,
                decoration: InputDecoration(
                  labelText: _t(en: 'Farm Pickup Location', hi: 'खेत से पिकअप स्थल', mr: 'शेत पिकअप ठिकाण'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t(en: 'Cancel', hi: 'रद्द', mr: 'रद्द करा')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC2410C),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ApiService.createSellProduceLot({
                'crop': cropCtrl.text,
                'variety': 'Super Export Grade',
                'quantityQuintals': double.tryParse(qtyCtrl.text) ?? 50.0,
                'expectedRate': int.tryParse(rateCtrl.text) ?? 2500,
                'village': villageCtrl.text,
                'grade': 'Grade A',
              });
              await _loadLots();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_t(
                      en: 'Lot published! Verified Vyaparis notified.',
                      hi: 'लॉट प्रकाशित! व्यापारियों को सूचित किया गया।',
                      mr: 'शेतमाल लॉट यशस्वीपणे नोंदवला! व्यापाऱ्यांना सूचना पाठवली.',
                    )),
                    backgroundColor: const Color(0xFFC2410C),
                  ),
                );
              }
            },
            child: Text(_t(en: 'Publish Lot', hi: 'लॉट प्रकाशित करें', mr: 'लॉट नोंदवा')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _loadLots,
      lang: widget.lang,
      title: _t(
        en: 'Sell Produce Lots (शेतमाल विक्री लॉट)',
        hi: 'फसल लॉट बेचें (Sell Lots)',
        mr: 'शेतमाल विक्री लॉट (Sell Produce Lots)',
      ),
      subtitle: _t(
        en: 'Connect directly with certified APMC Vyaparis & FPOs',
        hi: 'प्रमाणित व्यापारियों व एफपीओ से सीधे जुड़ें',
        mr: 'प्रमाणित व्यापारी व खरेदीदारांशी थेट जोडा व लिलाव करा',
      ),
      icon: Icons.sell_rounded,
      iconColor: const Color(0xFFC2410C),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_lots.length} ${_t(en: 'Active Produce Lots', hi: 'सक्रिय लॉट', mr: 'सक्रिय विक्री लॉट')}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF334155),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showCreateLotDialog,
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                label: Text(_t(en: 'Sell New Lot', hi: 'नया लॉट बेचें', mr: 'नवीन लॉट नोंदवा')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC2410C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: Color(0xFFC2410C)),
              ),
            )
          else
            ..._lots.map((lot) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x06000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.inventory_2_rounded, color: Color(0xFFC2410C), size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                lot['crop'] ?? '',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                '${lot['grade']} • ${lot['quantity']}',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            lot['status'] ?? 'Active',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF15803D),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16, color: Color(0xFFF1F5F9)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t(en: 'Farmer Base Rate', hi: 'आधार मूल्य', mr: 'अपेक्षित मूळ भाव'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                              ),
                              Text(
                                lot['expectedRate'] ?? '',
                                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _t(en: 'Top Vyapari Offer', hi: 'सर्वोच्च बोली', mr: 'सर्वोच्च लिलाव बोली'),
                                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF15803D), fontWeight: FontWeight.bold),
                              ),
                              Text(
                                lot['highestBid'] ?? 'No bids yet',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF15803D),
                                ),
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Text(
                          '${lot['village']} (${lot['pickupDistance'] ?? 'Direct Pickup'})',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                        ),
                      ],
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

// ==========================================
// 7. ALL SERVICES HUB MODAL SHEET ("See All")
// ==========================================
