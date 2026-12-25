import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/menu_tool_item.dart';
import '../screens/ecosystem/ecosystem_router.dart';
import '../theme/app_colors.dart';
import 'menu_feature_views.dart';

/// Opens the Agrovercity Menu Bottom Sheet modal matching `images_reference/menu/menu.png`.
/// [persona] scopes persona-conditional tiles (2026-12-25: Ratings & Reviews
/// appears only for the six transactional personas — see
/// MenuToolItem.ratingsPersonas).
void showAgrovercityMenuSheet(BuildContext context,
    {String? initialSelectedId, String lang = 'mr', String persona = ''}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => AgrovercityMenuSheet(
      initialSelectedId: initialSelectedId ?? 'shopping_mall',
      lang: lang,
      persona: persona,
      onClose: () => Navigator.pop(ctx),
    ),
  );
}

/// The Agrovercity Menu Sheet widget
class AgrovercityMenuSheet extends StatefulWidget {
  final String initialSelectedId;
  final String lang;
  final String persona;
  final VoidCallback? onClose;

  const AgrovercityMenuSheet({
    super.key,
    this.initialSelectedId = 'shopping_mall',
    this.lang = 'mr',
    this.persona = '',
    this.onClose,
  });

  @override
  State<AgrovercityMenuSheet> createState() => _AgrovercityMenuSheetState();
}

class _AgrovercityMenuSheetState extends State<AgrovercityMenuSheet> {
  late String _selectedToolId;

  @override
  void initState() {
    super.initState();
    _selectedToolId = widget.initialSelectedId;
  }

  void _onToolTap(MenuToolItem tool) {
    setState(() {
      _selectedToolId = tool.id;
    });

    // Dedicated web-parity pages first (docs/01); legacy sheet as fallback
    // for tiles not yet rebuilt.
    if (openEcosystemFeature(context, tool.id, lang: widget.lang)) return;
    showMenuFeatureModal(context, tool, lang: widget.lang);
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final maxHeight = mediaQuery.size.height * 0.92;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Drag Handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 48,
                height: 4.5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // 2. Menu Header matching reference image:
            // [9-dot Green Icon]  AGROVERCITY: (All Tools)   [X]
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
              child: Row(
                children: [
                  // 9-dot green grid icon
                  _build9DotGridIcon(),
                  const SizedBox(width: 10),

                  // Title: AGROVERCITY: (All Tools)
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: 'AGROVERCITY: ',
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                              letterSpacing: 0.2,
                            ),
                          ),
                          TextSpan(
                            text: '(All Tools)',
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Close 'X' button
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF0F172A),
                      size: 24,
                    ),
                    splashRadius: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    onPressed: widget.onClose ?? () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 4),

            // 3. 4-Column Responsive Grid of the All Tools tiles
            // (13 base tiles + Ratings & Reviews for the six transactional
            // personas — see MenuToolItem.ratingsPersonas).
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 18),
                child: _buildToolsGrid(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 9-dot green icon matching reference
  Widget _build9DotGridIcon() {
    return SizedBox(
      width: 22,
      height: 22,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(3, (row) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(3, (col) {
              return Container(
                width: 4.8,
                height: 4.8,
                decoration: BoxDecoration(
                  color: AppColors.primaryGreen,
                  borderRadius: BorderRadius.circular(1.2),
                ),
              );
            }),
          );
        }),
      ),
    );
  }

  /// 4-Column Grid (13 base tiles + the Ratings & Reviews tile for the six
  /// transactional personas — 2026-12-25).
  Widget _buildToolsGrid() {
    final tools = <MenuToolItem>[
      ...MenuToolItem.allTools,
      if (MenuToolItem.ratingsPersonas.contains(widget.persona))
        MenuToolItem.ratingsReviews,
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tools.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 8,
        mainAxisSpacing: 10,
        childAspectRatio: 0.70,
      ),
      itemBuilder: (context, index) {
        final tool = tools[index];
        final isSelected = tool.id == _selectedToolId;

        return _buildToolCard(tool, isSelected);
      },
    );
  }

  /// Single Tool Card
  Widget _buildToolCard(MenuToolItem tool, bool isSelected) {
    return GestureDetector(
      onTap: () => _onToolTap(tool),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? const Color(0xFF2E7D32) : const Color(0xFFE2E8F0),
            width: isSelected ? 1.6 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? const Color(0x1F2E7D32)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: isSelected ? 6 : 3,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Icon Square with pastel background
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: tool.iconBgColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Icon(
                  tool.icon,
                  color: tool.iconColor,
                  size: 24,
                ),
              ),
            ),

            const SizedBox(height: 6),

            // Single label in the user's selected language (2026-12-18):
            // the old fixed Marathi-title + English-subtitle pair is gone —
            // English-selected users see English only, and so on. Font sized
            // so the longest canonical labels (e.g. "My Land Records (7/12)")
            // wrap to two full lines inside the 4-column tile.
            Text(
              tool.titleFor(widget.lang),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10.8,
                fontWeight: FontWeight.w700,
                color: isSelected
                    ? const Color(0xFF14532D)
                    : const Color(0xFF0F172A),
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
