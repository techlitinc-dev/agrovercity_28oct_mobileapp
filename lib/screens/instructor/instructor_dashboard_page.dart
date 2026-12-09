// ==========================================================================
// GURUKUL INSTRUCTOR PAGE (docs/10) — Dashboard
// Web parity: /instructor/dashboard — profile/verification card, course &
// student stats, earnings card (gross/commission/net, next payout, on-hold).
// API: GET /v1/teachers/home (I1), /earnings (I11), /analytics (I11).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class InstructorDashboardPage extends StatefulWidget {
  final String lang;
  const InstructorDashboardPage({super.key, this.lang = 'en'});

  @override
  State<InstructorDashboardPage> createState() => _InstructorDashboardPageState();
}

class _InstructorDashboardPageState extends State<InstructorDashboardPage> {
  static const Color _accent = Color(0xFF0097A7);

  bool _loading = true;
  Map<String, dynamic> _home = {};
  Map<String, dynamic> _earnings = {};
  Map<String, dynamic> _analytics = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getTeacherHome(),
      ApiService.getTeacherEarnings(),
      ApiService.getTeacherAnalytics(),
    ]);
    if (!mounted) return;
    setState(() {
      _home = results[0];
      _earnings = results[1];
      _analytics = results[2];
      _loading = false;
    });
  }

  String _p(num? v) => '₹${((v ?? 0) / 100).round()}';

  @override
  Widget build(BuildContext context) {
    final profile = _home['profile'] is Map ? Map<String, dynamic>.from(_home['profile'] as Map) : <String, dynamic>{};
    final verification = _home['verification'] is Map ? Map<String, dynamic>.from(_home['verification'] as Map) : <String, dynamic>{};
    final stats = _home['stats'] is Map ? Map<String, dynamic>.from(_home['stats'] as Map) : <String, dynamic>{};
    final verified = verification['identityVerified'] == true && verification['expertiseVerified'] == true;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: _accent,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: _accent)),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          farmerCard(
                            borderColor: verified ? const Color(0xFFA5D6A7) : const Color(0xFFFFE082),
                            child: Row(
                              children: [
                                Icon(verified ? Icons.verified_rounded : Icons.gpp_maybe_rounded,
                                    color: verified ? const Color(0xFF2E7D32) : const Color(0xFFB45309), size: 24),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(strOf(profile, ['name'], '—'),
                                          style: GoogleFonts.inter(
                                              fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
                                      Text(
                                        strOf(profile, ['headline']).isEmpty
                                            ? strOf(profile, ['qualification'], '—')
                                            : strOf(profile, ['headline']),
                                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF64748B)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                farmerStatusChip(
                                  verified
                                      ? trLang(widget.lang, 'Verified', 'सत्यापित', 'सत्यापित')
                                      : trLang(widget.lang, 'Unverified', 'असत्यापित', 'असत्यापित'),
                                  verified ? const Color(0xFF047857) : const Color(0xFFB45309),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              _stat(trLang(widget.lang, 'Courses', 'कोर्स', 'कोर्स'), '${stats['totalCourses'] ?? _analytics['coursesCount'] ?? 0}'),
                              _stat(trLang(widget.lang, 'Published', 'प्रकाशित', 'प्रकाशित'), '${stats['publishedCourses'] ?? 0}'),
                              _stat(trLang(widget.lang, 'Students', 'छात्र', 'विद्यार्थी'), '${stats['totalStudents'] ?? _analytics['studentsCount'] ?? 0}'),
                            ].expand((w) => [Expanded(child: w), const SizedBox(width: 8)]).toList()
                              ..removeLast(),
                          ),
                          const SizedBox(height: 12),
                          farmerCard(
                            borderColor: _accent.withValues(alpha: 0.25),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      trLang(widget.lang, 'Earnings', 'कमाई', 'कमाई'),
                                      style: GoogleFonts.inter(
                                          fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                                    ),
                                    const Spacer(),
                                    if (_earnings['onHold'] == true)
                                      farmerStatusChip(
                                        trLang(widget.lang, 'On hold', 'रोके', 'थांबले'),
                                        const Color(0xFFB45309),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _money(trLang(widget.lang, 'Gross', 'सकल', 'एकूण'), _p(numOf(_earnings, ['grossPaisa'])), const Color(0xFF047857)),
                                    _money('${trLang(widget.lang, 'Commission', 'कमीशन', 'कमिशन')} ${(numOf(_earnings, ['commissionPct']) ?? 0).toStringAsFixed(0)}%',
                                        _p(numOf(_earnings, ['commissionPaisa'])), const Color(0xFFB45309)),
                                    _money(trLang(widget.lang, 'Net', 'निव्वळ', 'निव्वळ'), _p(numOf(_earnings, ['netPaisa'])), _accent),
                                  ],
                                ),
                                const Divider(height: 18),
                                Row(
                                  children: [
                                    _money(trLang(widget.lang, 'Enrolments', 'नामांकन', 'अ‍ॅडमिशन'),
                                        '${stats['totalEnrolments'] ?? 0}', const Color(0xFF1D4ED8)),
                                    _money(trLang(widget.lang, 'Next payout', 'अगला भुगतान', 'पुढील देयक'),
                                        strOf(_earnings, ['nextPayoutDate'], '—'), const Color(0xFF64748B)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF00838F), Color(0xFF0097A7), Color(0xFF00ACC1)],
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
                child: const Icon(Icons.co_present_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Dashboard', 'डैशबोर्ड', 'डॅशबोर्ड'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Gurukul cockpit', 'गुरुकुल कॉकपिट', 'गुरुकुल कॉकपिट'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B))),
          const SizedBox(height: 2),
          Text(label,
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _money(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8))),
          const SizedBox(height: 3),
          Text(value,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
