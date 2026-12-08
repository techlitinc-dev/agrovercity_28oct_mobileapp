import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/kyc_model.dart';
import '../models/user_model.dart';
import '../screens/kyc_verification_screen.dart';
import '../screens/profile/edit_profile_screen.dart';
import '../services/api_service.dart';

/// Profile completion — computed only from data the user has actually
/// provided. Fields skipped during registration simply count as incomplete;
/// nothing is fabricated to inflate the percentage.
///
/// KYC (e-KYC / DigiLocker verification) is the 10th item: the account is
/// only "complete" when the identity is verified too (mainfeatures.md §2.1
/// treats Identity Verification as part of account setup).
class ProfileCompletion {
  /// Profile fields editable in "Edit Profile".
  static const int profileFields = 9;

  /// Profile fields + e-KYC verification.
  static const int totalFields = 10;

  static int filledCount(UserModel user) {
    var filled = 0;
    if (user.name.trim().isNotEmpty) filled++;
    if ((user.email ?? '').trim().isNotEmpty) filled++;
    if ((user.state ?? '').trim().isNotEmpty) filled++;
    if ((user.district ?? '').trim().isNotEmpty) filled++;
    if ((user.village ?? '').trim().isNotEmpty) filled++;
    if (user.landAreaAcres > 0) filled++;
    if ((user.soilType ?? '').trim().isNotEmpty) filled++;
    if ((user.irrigationType ?? '').trim().isNotEmpty) filled++;
    if (user.activeCrops.isNotEmpty) filled++;
    return filled;
  }

  /// 0–100. [kycVerified] comes from GET /v1/kyc/me (`kycStatus: verified`).
  static int percentOf(UserModel user, {bool kycVerified = false}) {
    final filled = filledCount(user) + (kycVerified ? 1 : 0);
    return ((filled / totalFields) * 100).round();
  }
}

/// Home-page note shown on the profile area while the account is incomplete:
/// "Complete your profile — X%". Profile fields come from [user]; KYC status
/// is fetched live (GET /v1/kyc/me — reachable with pendingKyc tokens too).
///
/// Tapping opens Edit Profile — or the DigiLocker verification flow directly
/// when only e-KYC remains. Renders nothing once everything is complete.
class ProfileCompletionBadge extends StatefulWidget {
  final UserModel user;
  final ValueChanged<UserModel>? onUpdated;

  const ProfileCompletionBadge({
    super.key,
    required this.user,
    this.onUpdated,
  });

  @override
  State<ProfileCompletionBadge> createState() =>
      _ProfileCompletionBadgeState();
}

class _ProfileCompletionBadgeState extends State<ProfileCompletionBadge> {
  late Future<Map<String, dynamic>?> _kycFuture;

  @override
  void initState() {
    super.initState();
    _kycFuture = _fetchKyc();
  }

  Future<Map<String, dynamic>?> _fetchKyc() async {
    try {
      return await ApiService.getKycMe();
    } catch (_) {
      // Offline / unreachable — treat KYC as unverified rather than hiding
      // the badge.
      return null;
    }
  }

  void _refreshKyc() {
    setState(() {
      _kycFuture = _fetchKyc();
    });
  }

  Future<void> _openCompleter(
      BuildContext context, bool fieldsComplete, bool kycVerified) async {
    // Only e-KYC remains — go straight to DigiLocker verification.
    if (fieldsComplete && !kycVerified) {
      final result = await Navigator.push<KycVerificationResult>(
        context,
        MaterialPageRoute(
          builder: (_) => const KycVerificationScreen(isStandalone: true),
        ),
      );
      if (result != null && result.isVerified && mounted) {
        _refreshKyc();
      }
      return;
    }
    final updated = await Navigator.push<UserModel>(
      context,
      MaterialPageRoute(builder: (_) => EditProfileScreen(user: widget.user)),
    );
    if (updated != null) widget.onUpdated?.call(updated);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _kycFuture,
      builder: (context, snapshot) {
        final kycVerified =
            snapshot.data?['kycStatus']?.toString() == 'verified';
        final percent = ProfileCompletion.percentOf(
          widget.user,
          kycVerified: kycVerified,
        );
        if (percent >= 100) return const SizedBox.shrink();

        final fieldsComplete =
            ProfileCompletion.filledCount(widget.user) >=
                ProfileCompletion.profileFields;
        final progressColor = percent < 40
            ? const Color(0xFFD97706)
            : const Color(0xFF1E7B44);

        return GestureDetector(
          onTap: () => _openCompleter(context, fieldsComplete, kycVerified),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF9E6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.55)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(Icons.account_circle_outlined,
                    size: 20, color: progressColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Complete your profile — $percent%',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF7C2D12),
                        ),
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: percent / 100,
                          minHeight: 5,
                          backgroundColor: const Color(0xFFFDE68A),
                          valueColor:
                              AlwaysStoppedAnimation<Color>(progressColor),
                        ),
                      ),
                      if (!kycVerified) ...[
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const Icon(Icons.gpp_maybe_rounded,
                                size: 12, color: Color(0xFFB45309)),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'e-KYC: pending verification',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFB45309),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  fieldsComplete && !kycVerified
                      ? 'Verify e-KYC'
                      : 'Complete now',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: progressColor,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded,
                    size: 18, color: progressColor),
              ],
            ),
          ),
        );
      },
    );
  }
}
