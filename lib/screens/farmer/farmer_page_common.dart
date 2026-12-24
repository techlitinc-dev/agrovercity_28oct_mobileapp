import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ============================================================================
// FARMER PAGES — shared scaffolding & helpers (docs/02)
// Every farmer feature is a dedicated page pushed from the landing grid.
// Pages share the emerald-gradient app bar, live-server badge, pill tab
// bars, pastel cards and EN/HI/MR helpers defined here.
// ============================================================================

String trLang(String lang, String en, String hi, String mr) {
  if (lang == 'hi') return hi;
  if (lang == 'mr') return mr;
  return en;
}

/// Emerald-gradient page scaffold matching the farmer landing header theme
/// (`#2E7D32 → #388E3C → #43A047`) with back navigation and live badge.
// ignore: non_constant_identifier_names
Widget FarmerPageScaffold({
  required BuildContext context,
  required String title,
  required String subtitle,
  required IconData icon,
  required Color iconColor,
  required Widget child,
  bool scrollable = true,
  Future<void> Function()? onRefresh,
  String lang = 'en',
}) {
  return Scaffold(
    backgroundColor: const Color(0xFFF8FAFC),
    body: Column(
      children: [
        Container(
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
                    child: Icon(icon, color: Colors.white, size: 22),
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
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          subtitle,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (onRefresh != null) ...[
                    FarmerRefreshButton(onRefresh: onRefresh, lang: lang),
                    const SizedBox(width: 8),
                  ],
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
                          decoration: const BoxDecoration(
                            color: Color(0xFF00E676),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Live',
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: scrollable
              ? SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  child: child,
                )
              : child,
        ),
      ],
    ),
  );
}

Widget farmerTabPills({
  required List<String> tabs,
  required int selected,
  required Color color,
  required ValueChanged<int> onTap,
}) {
  return Container(
    margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: List.generate(tabs.length, (i) {
        final active = i == selected;
        // Pro paint order: the fill lives in the Material UNDER the InkWell
        // so it stays solid on tap; the ripple paints above it and tints
        // white on the active pill instead of veiling it grey.
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: active ? color : Colors.transparent),
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              builder: (context, fill, child) => Material(
                color: fill ?? Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
              child: InkWell(
                onTap: () => onTap(i),
                borderRadius: BorderRadius.circular(8),
                splashColor: active ? Colors.white24 : Colors.black.withValues(alpha: 0.08),
                highlightColor:
                    active ? Colors.white.withValues(alpha: 0.14) : Colors.black.withValues(alpha: 0.05),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    tabs[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: active ? Colors.white : const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    ),
  );
}

Widget farmerCard({required Widget child, Color borderColor = const Color(0xFFE2E8F0), EdgeInsetsGeometry padding = const EdgeInsets.all(14)}) {
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: borderColor),
      boxShadow: const [
        BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 3)),
      ],
    ),
    child: child,
  );
}

Widget farmerStatusChip(String label, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: color),
    ),
  );
}

Widget farmerEmptyState(IconData icon, String title, String subtitle, Color color) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 36),
    child: Column(
      children: [
        Icon(icon, size: 44, color: color.withValues(alpha: 0.45)),
        const SizedBox(height: 12),
        Text(
          title,
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8)),
        ),
      ],
    ),
  );
}

InputDecoration farmerInputDeco(String label, {IconData? icon, String? hint}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF64748B)),
    hintStyle: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF94A3B8)),
    prefixIcon: icon != null ? Icon(icon, size: 18, color: const Color(0xFF94A3B8)) : null,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
    ),
  );
}

void farmerToast(BuildContext context, String message, Color color) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: color, behavior: SnackBarBehavior.floating),
  );
}

String strOf(Map<String, dynamic> m, List<String> keys, [String fallback = '']) {
  for (final k in keys) {
    final v = m[k];
    if (v != null && v.toString().isNotEmpty) return v.toString();
  }
  return fallback;
}

/// Header refresh button shown on every farmer feature page. Spins while the
/// page's reload future is in flight and ignores taps until it completes.
class FarmerRefreshButton extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final String lang;

  const FarmerRefreshButton({super.key, required this.onRefresh, this.lang = 'en'});

  @override
  State<FarmerRefreshButton> createState() => _FarmerRefreshButtonState();
}

class _FarmerRefreshButtonState extends State<FarmerRefreshButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _busy = false;

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (_busy) return;
    setState(() => _busy = true);
    _spin.repeat();
    try {
      await widget.onRefresh();
    } finally {
      _spin.stop();
      _spin.reset();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: trLang(widget.lang, 'Refresh', 'रिफ्रेश', 'रीफ्रेश'),
      child: InkWell(
        onTap: _handleTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
          ),
          child: RotationTransition(
            turns: _spin,
            child: const Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
          ),
        ),
      ),
    );
  }
}

num? numOf(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final v = m[k];
    if (v is num) return v;
    if (v != null) return num.tryParse(v.toString());
  }
  return null;
}
