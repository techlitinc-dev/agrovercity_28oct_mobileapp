import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

/// Helper to render consistent Agrovercity Modal Container
Widget _buildServicesSheetWrapper({
  required BuildContext context,
  required String title,
  required String subtitle,
  required IconData icon,
  required Color iconColor,
  required Widget child,
}) {
  final sheetHeight = MediaQuery.of(context).size.height * 0.88;

  return SizedBox(
    height: sheetHeight,
    child: Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 44,
                height: 4.5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: iconColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.inter(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: const Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  // Server live badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFA5D6A7)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF2E7D32),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '65.20.92.22',
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF2E7D32),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 22),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),

            // Scrollable body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: child,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ==========================================
// 7. ALL SERVICES HUB MODAL SHEET ("See All")
// ==========================================
class AllServicesHubSheet extends StatelessWidget {
  final String lang;
  final Function(String serviceType) onSelectService;

  const AllServicesHubSheet({
    super.key,
    this.lang = 'en',
    required this.onSelectService,
  });

  String _t({required String en, required String hi, required String mr}) {
    if (lang == 'hi') return hi;
    if (lang == 'mr') return mr;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    final services = [
      {
        'id': 'farmer_cockpit',
        'titleEn': 'Farmer Cockpit',
        'titleHi': 'किसान कॉकपिट',
        'titleMr': 'शेतकरी कॉकपिट',
        'descEn': 'Live telemetry, land area & farm status',
        'descHi': 'लाइव टेलीमेट्री, भूमि एवं कृषि स्थिति',
        'descMr': 'थेट शेती नियंत्रण केंद्र व टेलीमेट्री',
        'icon': Icons.speed_rounded,
        'color': const Color(0xFF1E7B44),
        'bgColor': const Color(0xFFEBF7EE),
      },
      {
        'id': 'my_crops',
        'titleEn': 'My Crops',
        'titleHi': 'मेरी फसलें',
        'titleMr': 'माझी पिके',
        'descEn': 'Standing field cycles, stage & irrigation',
        'descHi': 'सक्रिय फसलें, अवस्था एवं सिंचन',
        'descMr': 'उभी पिके, तोडणीचे दिवस व नियोजन',
        'icon': Icons.grass_rounded,
        'color': const Color(0xFFB45309),
        'bgColor': const Color(0xFFFFF3E3),
      },
      {
        'id': 'ai_crop_plan',
        'titleEn': 'AI Crop Plan',
        'titleHi': 'AI फसल योजना',
        'titleMr': 'AI पीक नियोजन',
        'descEn': '90-day roadmap, NPK dosage & ROI estimate',
        'descHi': '90-दिवसीय कार्ययोजना, उर्वरक एवं लाभ',
        'descMr': '९०-दिवसीय कृती आराखडा, खते व नफा अंदाज',
        'icon': Icons.psychology_rounded,
        'color': const Color(0xFF1D4ED8),
        'bgColor': const Color(0xFFEBF5FE),
      },
      {
        'id': 'ai_crop_doctor',
        'titleEn': 'AI Crop Doctor',
        'titleHi': 'AI फसल डॉक्टर',
        'titleMr': 'AI पीक डॉक्टर',
        'descEn': 'Photo scan diagnosis & bio prescriptions',
        'descHi': 'फोटो स्कैन रोग पहचान व जैविक उपचार',
        'descMr': 'पानांचा फोटो स्कॅन व सेंद्रिय औषध योजना',
        'icon': Icons.health_and_safety_rounded,
        'color': const Color(0xFFBE123C),
        'bgColor': const Color(0xFFFCEEEF),
      },
      {
        'id': 'live_mandi_prices',
        'titleEn': 'Live Mandi Prices',
        'titleHi': 'लाइव मंडी भाव',
        'titleMr': 'थेट बाजार भाव',
        'descEn': 'Real-time APMC wholesale auction ticker',
        'descHi': 'एपीएमसी थोक नीलामी भाव एवं आवक',
        'descMr': 'एपीएमसी घाऊक लिलाव भाव व आवक',
        'icon': Icons.storefront_rounded,
        'color': const Color(0xFFA16207),
        'bgColor': const Color(0xFFFFFCE6),
      },
      {
        'id': 'sell_produce_lots',
        'titleEn': 'Sell Produce Lots',
        'titleHi': 'फसल लॉट बेचें',
        'titleMr': 'शेतमाल विक्री लॉट',
        'descEn': 'List farm harvest for certified vyaparis',
        'descHi': 'व्यापारियों को सीधे फसल बेचें व बोली पाएं',
        'descMr': 'व्यापाऱ्यांना शेतमाल विक्रीस नोंदवा',
        'icon': Icons.sell_rounded,
        'color': const Color(0xFFC2410C),
        'bgColor': const Color(0xFFF8EFEA),
      },
    ];

    return _buildServicesSheetWrapper(
      context: context,
      title: _t(
        en: 'All Services (सर्व सेवा)',
        hi: 'सभी सेवाएं (All Services)',
        mr: 'सर्व सेवा (All Services Hub)',
      ),
      subtitle: _t(
        en: '6 Integrated core agricultural services • 65.20.92.22:8000',
        hi: '6 एकीकृत मुख्य कृषि सेवाएं • 65.20.92.22:8000',
        mr: '६ एकात्मिक शेतकरी सेवा • थेट सर्व्हर जोडणी',
      ),
      icon: Icons.grid_view_rounded,
      iconColor: AppColors.primaryGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...services.map((s) {
            final title = _t(
              en: s['titleEn'] as String,
              hi: s['titleHi'] as String,
              mr: s['titleMr'] as String,
            );
            final desc = _t(
              en: s['descEn'] as String,
              hi: s['descHi'] as String,
              mr: s['descMr'] as String,
            );
            final color = s['color'] as Color;
            final bgColor = s['bgColor'] as Color;
            final icon = s['icon'] as IconData;
            final id = s['id'] as String;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () {
                  Navigator.pop(context);
                  onSelectService(id);
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: color.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0A000000),
                              blurRadius: 4,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: color, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              desc,
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}


void showAllServicesHubSheet(
  BuildContext context, {
  String lang = 'en',
  required Function(String serviceType) onSelectService,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => AllServicesHubSheet(
      lang: lang,
      onSelectService: onSelectService,
    ),
  );
}
