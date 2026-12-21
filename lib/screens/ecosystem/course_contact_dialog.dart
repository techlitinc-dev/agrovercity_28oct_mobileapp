// ==========================================================================
// PAID COURSE — "CONTACT INSTRUCTOR TO ENROLL" UNLOCK DIALOG
// Opens the chat window with the course instructor after the server unlock
// (POST /v1/courses/{id}/contact-requests — CourseContactRequestIn).
// Mirrors website CourseCatalogView De modal:
//   - Listed price note (pay directly outside Agrovercity; instructor grants
//     access after receiving payment)
//   - Terms text (canonical `ze` string, verbatim for termsVersion '2026-11-01')
//     + acceptance checkbox
//   - 4-digit MPIN (required by CourseContactRequestIn; server verifies, never
//     stores) + optional first message sent straight into the chat room
// Server gates (live-verified): KYC_REQUIRED (learner/instructor KYC) comes
// BEFORE terms/MPIN — on KYC error show reason + Complete KYC shortcut and
// keep the dialog open for retry. Wrong MPIN / other errors stay inline.
// On success returns `roomId` via Navigator.pop(context, roomId) so the
// caller opens ChatThreadPage cleanly on its own Navigator stack.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../instructor/instructor_chat_navigation.dart';
import '../farmer/farmer_page_common.dart';
import '../kyc_verification_screen.dart';

const String kCourseContactTermsVersion = '2026-11-01';
const String kCourseContactTermsText =
    'Agrovercity only connects learners and instructors. Course price, payment, access, refunds, and disputes are handled directly between the learner and instructor. Payment is made outside Agrovercity and is not verified by Agrovercity. The instructor is responsible for granting course access after receiving payment. After confirmation, contact details will be shared between both parties.';

class CourseContactDialog extends StatefulWidget {
  final Map<String, dynamic> course;
  final String lang;

  const CourseContactDialog({super.key, required this.course, this.lang = 'en'});

  @override
  State<CourseContactDialog> createState() => _CourseContactDialogState();
}

class _CourseContactDialogState extends State<CourseContactDialog> {
  static const Color _accent = Color(0xFFF57C00);

  final _mpinCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  bool _terms = false;
  bool _busy = false;
  String? _error;
  bool _needsKyc = false;

  @override
  void dispose() {
    _mpinCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_busy &&
      _terms &&
      _mpinCtrl.text.trim().length == 4 &&
      RegExp(r'^\d{4}$').hasMatch(_mpinCtrl.text.trim());

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final courseId = strOf(widget.course, ['id', 'courseId']);
    final mpin = _mpinCtrl.text.trim();
    final initialMsg = _msgCtrl.text.trim();
    setState(() {
      _busy = true;
      _error = null;
      _needsKyc = false;
    });
    try {
      final res = await ApiService.requestCourseContact(
        courseId,
        mpin: mpin,
        termsVersion: kCourseContactTermsVersion,
      );
      var roomId = extractChatRoomId(res);
      if (roomId.isEmpty) {
        try {
          roomId = extractChatRoomId(await ApiService.openCourseInstructorChat(courseId));
        } catch (_) {}
      }
      if (roomId.isEmpty) {
        throw ApiException(trLang(widget.lang,
            'Contact unlocked but chat room id was not returned — tap Contact Instructor again.',
            'संपर्क अनलॉक हुआ लेकिन चैट रूम आईडी नहीं मिली — पुनः Contact Instructor दबाएं।',
            'संपर्क अनलॉक झाला पण चॅट रूम आयडी मिळाली नाही — पुन्हा Contact Instructor दाबा.'));
      }
      if (initialMsg.isNotEmpty) {
        try {
          await ApiService.sendChatRoomMessage(roomId, initialMsg);
        } catch (_) {
          // Chat window still opens even if the pre-typed message failed to post.
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(roomId);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        _needsKyc = e.code == 'KYC_REQUIRED' ||
            e.code == 'INSTRUCTOR_KYC_REQUIRED' ||
            e.message.toLowerCase().contains('kyc');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = trLang(widget.lang, 'Could not open chat — please try again.',
            'चैट नहीं खुल सकी — कृपया पुनः प्रयास करें।', 'चॅट उघडता आली नाही — पुन्हा प्रयत्न करा.');
      });
    }
  }

  Future<void> _openKyc() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const KycVerificationScreen(
          isStandalone: true,
          stepLabel: 'e-KYC',
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _needsKyc = false;
      _error = null;
      _mpinCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final title = strOf(widget.course, ['title', 'name'], 'Course');
    final instructorName = strOf(widget.course, ['instructorName', 'instructor'], '');
    final price = numOf(widget.course, ['priceRupees', 'price']) ?? 0;
    final currency = strOf(widget.course, ['currency'], 'INR');

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
      contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
      actionsPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            instructorName.isNotEmpty
                ? trLang(lang, 'Contact $instructorName', '$instructorName से संपर्क', '$instructorName शी संपर्क')
                : trLang(lang, 'Contact Instructor', 'प्रशिक्षक से संपर्क करें', 'प्रशिक्षकांशी संपर्क करा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
          ),
          Text(title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B))),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Text(
                  trLang(lang,
                      'Listed price: $currency ${price.round()}. Pay the instructor directly (UPI / cash / any way you both agree). Agrovercity does not verify payment or provide refunds — the instructor grants course access after receiving your payment.',
                      'सूचीबद्ध मूल्य: $currency ${price.round()}. प्रशिक्षक को सीधे भुगतान करें। Agrovercity भुगतान सत्यापित नहीं करता — भुगतान मिलने पर प्रशिक्षक पहुँच देते हैं।',
                      'नमूद केलेली किंमत: $currency ${price.round()}. प्रशिक्षकाला थेट पैसे द्या. Agrovercity पेमेंट तपासत नाही — पैसे मिळाल्यावर प्रशिक्षक प्रवेश देतात.'),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF92400E), height: 1.4),
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _busy ? null : () => setState(() => _terms = !_terms),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _terms,
                          activeColor: _accent,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _terms = v ?? false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          kCourseContactTermsText,
                          style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569), height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _mpinCtrl,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: farmerInputDeco(
                  trLang(lang, 'Enter your 4-digit MPIN *', 'अपना 4 अंकों का MPIN दर्ज करें *', 'तुमचा 4 अंकी MPIN टाका *'),
                  hint: '••••',
                ).copyWith(counterText: ''),
              ),
              Text(
                trLang(lang,
                    'Confirms the terms and unlocks contact details + chat with the instructor',
                    'शर्तें सुनिश्चित करता है और संपर्क विवरण + प्रशिक्षक चैट अनलॉक करता है',
                    'अटीची पुष्टी करतो आणि संपर्क तपशील + प्रशिक्षक चॅट अनलॉक करतो'),
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _msgCtrl,
                maxLines: 2,
                maxLength: 500,
                decoration: farmerInputDeco(
                  trLang(lang, 'Message to instructor (optional)', 'प्रशिक्षक को संदेश (वैकल्पिक)', 'प्रशिक्षकाला संदेश (ऐच्छिक)'),
                  hint: trLang(lang, 'Type a message for enrollment…', 'नामांकन के लिए संदेश लिखें…', 'नाव नोंदणीसाठी संदेश लिहा…'),
                ).copyWith(counterText: ''),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(_error!,
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.red.shade700)),
                ),
              ],
              if (_needsKyc) ...[
                const SizedBox(height: 8),
                Text(
                  trLang(lang,
                      'Complete your identity KYC and try again. If your KYC is already verified, the instructor needs to complete theirs on their own account.',
                      'अपनी पहचान KYC पूरी करें और पुनः प्रयास करें। यदि आपकी KYC पहले से सत्यापित है तो प्रशिक्षक को अपने खाते पर KYC पूरी करनी होगी।',
                      'तुमचे ओळख KYC पूर्ण करा आणि पुन्हा प्रयत्न करा. तुमची KYC आधीच पडताळणी केली असल्यास प्रशिक्षकाला स्वतःच्या खात्यावर KYC पूर्ण करायची असते.'),
                  style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF475569), height: 1.35),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF047857),
                    side: BorderSide(color: Colors.green.shade300),
                  ),
                  onPressed: _busy ? null : _openKyc,
                  icon: const Icon(Icons.verified_user_outlined, size: 17),
                  label: Text(trLang(lang, 'Complete KYC', 'KYC पूरी करें', 'KYC पूर्ण करा')),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(trLang(lang, 'Cancel', 'रद्द', 'रद्द करा')),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
          onPressed: _canSubmit ? _submit : null,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.chat_bubble_rounded, size: 17),
          label: Text(
            trLang(lang, 'Open Chat Window', 'चैट खिड़की खोलें', 'चॅट विंडो उघडा'),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
