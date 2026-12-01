import 'dart:io';

import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';

/// The signed-in user's profile photo.
///
/// Renders [UserModel.photoUrl] (server-hosted or, for pendingKyc-queued
/// photos, an on-device path) as a fitted circle, falling back to the
/// bundled asset when no photo is set or loading fails.
class UserAvatar extends StatelessWidget {
  final UserModel user;
  final double size;

  /// Bundled asset used when the user has no photo (or it fails to load).
  final String fallbackAsset;

  const UserAvatar({
    super.key,
    required this.user,
    this.size = 48,
    this.fallbackAsset = 'assets/images/user_avatar_rajesh.png',
  });

  @override
  Widget build(BuildContext context) {
    final photo = user.photoUrl;
    if (photo != null && photo.isNotEmpty) {
      // A queued pendingKyc photo is an on-device file path; a synced one is
      // a server path (absolute http(s) or root-relative /local-uploads/...).
      final isLocalFile = !photo.startsWith('http') &&
          photo.startsWith('/') &&
          File(photo).existsSync();
      final ImageProvider provider = isLocalFile
          ? FileImage(File(photo))
          : NetworkImage(ApiService.absoluteMediaUrl(photo));
      return ClipOval(
        child: Image(
          image: provider,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _fallback(context),
        ),
      );
    }
    return _fallback(context);
  }

  Widget _fallback(BuildContext context) {
    return ClipOval(
      child: Image.asset(
        fallbackAsset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          width: size,
          height: size,
          color: const Color(0xFFE8F5E9),
          child: const Icon(
            Icons.person_rounded,
            color: Color(0xFF2E7D32),
            size: 24,
          ),
        ),
      ),
    );
  }
}
