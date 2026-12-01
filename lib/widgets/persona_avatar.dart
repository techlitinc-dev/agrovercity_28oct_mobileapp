import 'package:flutter/material.dart';
import '../models/persona_option.dart';

/// Circular user/persona face avatar backed by the Agrovercity portrait
/// assets (`user_avatar_face.png` / `farmer_avatar.png` — the same
/// reference portrait). Falls back to the persona's pastel icon on error.
class PersonaAvatar extends StatelessWidget {
  final PersonaOption persona;

  /// Face asset to render. Defaults to the generic user face.
  final String assetPath;

  final double size;

  /// Border color around the face (persona accent when not given).
  final Color? ringColor;

  /// Ring width; 0 disables the ring.
  final double ringWidth;

  /// White inner border like the reference profile photo.
  final bool whiteBorder;

  const PersonaAvatar({
    super.key,
    required this.persona,
    this.assetPath = 'assets/images/user_avatar_face.png',
    this.size = 44,
    this.ringColor,
    this.ringWidth = 2,
    this.whiteBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    final ring = ringColor ?? persona.iconColor;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: ring,
          width: ringWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        assetPath,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: persona.iconBgColor,
          child: Icon(persona.icon, size: size * 0.5, color: persona.iconColor),
        ),
      ),
    );
  }
}
