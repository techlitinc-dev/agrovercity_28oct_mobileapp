// ==========================================================================
// SHARED EQUIPMENT CHAT-LOCK SHEET (docs/02, docs/08)
// Shown when a booking chat refuses to open (409 CHAT_LOCKED — the booking
// chat room is gated on booking confirmation + contract e-sign server-side).
// Instead of a dead-end toast, both personas get the actions that unlock it:
//   owner  — Accept Booking · Generate Contract · E-sign · Retry Chat
//   farmer — E-sign Contract · Retry Chat (owner acceptance is required first)
// Used by the owner's My Chat desk, the owner's Booking Requests page and
// the farmer's Rent Machinery chat attempts (post-accept included).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

Future<void> showEquipmentChatLockedSheet(
  BuildContext context, {
  required String lang,
  required String bookingId,
  required bool isOwner,
  required Color accent,
  VoidCallback? onRetry,
  VoidCallback? onChanged,
}) async {
  await showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _ChatLockSheet(
      lang: lang,
      bookingId: bookingId,
      isOwner: isOwner,
      accent: accent,
      onRetry: onRetry,
      onChanged: onChanged,
    ),
  );
}

class _ChatLockSheet extends StatefulWidget {
  final String lang;
  final String bookingId;
  final bool isOwner;
  final Color accent;
  final VoidCallback? onRetry;
  final VoidCallback? onChanged;

  const _ChatLockSheet({
    required this.lang,
    required this.bookingId,
    required this.isOwner,
    required this.accent,
    this.onRetry,
    this.onChanged,
  });

  @override
  State<_ChatLockSheet> createState() => _ChatLockSheetState();
}

class _ChatLockSheetState extends State<_ChatLockSheet> {
  bool _busy = false;
  String? _error;
  String? _done;

  Future<void> _run(Future<void> Function() action, String successMsg) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
    });
    try {
      await action();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = successMsg;
      });
      widget.onChanged?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  Future<void> _esign() async {
    if (_busy) return;
    final mpinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(trLang(widget.lang, 'E-sign Contract', 'अनुबंध ई-साइन करें', 'करार ई-साइन करा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              trLang(widget.lang, 'Enter your 4-digit MPIN to e-sign the contract and unlock the booking chat.',
                  'बुकिंग चैट खोलने के लिए अनुबंध ई-साइन करने हेतु अपना 4-अंकों का MPIN डालें।',
                  'बुकिंग चॅट उघडण्यासाठी करार ई-साइन करण्यासाठी तुमचा 4-अंकी MPIN टाका.'),
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF475569)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: mpinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: farmerInputDeco(trLang(widget.lang, 'MPIN', 'MPIN', 'MPIN'), icon: Icons.lock_outline_rounded),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: widget.accent, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, mpinCtrl.text.trim().length == 4),
            child: Text(trLang(widget.lang, 'E-sign', 'ई-साइन', 'ई-साइन')),
          ),
        ],
      ),
    );
    final mpin = mpinCtrl.text.trim();
    if (ok != true || mpin.length != 4) return;
    await _run(
      () => ApiService.esignEquipmentContract(widget.bookingId, mpin: mpin),
      trLang(widget.lang, 'Contract e-signed — tap Retry Chat to open the chat.',
          'अनुबंध ई-साइन हुआ — चैट खोलने के लिए Retry Chat दबाएं।', 'करार ई-साइन झाला — चॅट उघडण्यासाठी Retry Chat दाबा.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            trLang(lang, 'Chat unlocks after booking confirmation and contract e-sign',
                'चैट बुकिंग पुष्टि और अनुबंध ई-साइन के बाद खुलती है', 'चॅट बुकिंग निश्चिती व करार ई-साइननंतर उघडते'),
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          Text(
            widget.isOwner
                ? trLang(lang, 'Complete these steps to open the chat window with the farmer.',
                    'किसान के साथ चैट विंडो खोलने के लिए ये चरण पूरे करें।', 'शेतकऱ्यासोबत चॅट विंडो उघडण्यासाठी ही पायरी पूर्ण करा.')
                : trLang(lang, 'The owner accepts the booking and both parties e-sign the contract — then the chat opens.',
                    'मालिक बुकिंग स्वीकारता है और दोनों पक्ष अनुबंध ई-साइन करते हैं — फिर चैट खुलती है।',
                    'मालक बुकिंग मान्य करतो व दोन्ही पक्ष करार ई-साइन करतात — मग चॅट उघडते.'),
            style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (widget.isOwner) ...[
                ElevatedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => ApiService.approveEquipmentBooking(widget.bookingId),
                            trLang(lang, 'Booking accepted — now generate the contract and e-sign.',
                                'बुकिंग स्वीकारी — अब अनुबंध बनाएं और ई-साइन करें।', 'बुकिंग मान्य — आता करार तयार करा व ई-साइन करा.'),
                          ),
                  icon: const Icon(Icons.check_rounded, size: 14),
                  label: Text(trLang(lang, 'Accept Booking', 'बुकिंग स्वीकारें', 'बुकिंग मान्य करा')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.accent,
                    foregroundColor: Colors.white,
                    textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () async => await ApiService.generateEquipmentContract(widget.bookingId),
                            trLang(lang, 'Contract generated — both parties e-sign next.',
                                'अनुबंध तैयार — अब दोनों पक्ष ई-साइन करें।', 'करार तयार — आता दोन्ही पक्ष ई-साइन करतात.'),
                          ),
                  icon: const Icon(Icons.description_outlined, size: 14),
                  label: Text(trLang(lang, 'Generate Contract', 'अनुबंध बनाएं', 'करार तयार करा')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.accent,
                    textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              OutlinedButton.icon(
                onPressed: _busy ? null : _esign,
                icon: const Icon(Icons.draw_outlined, size: 14),
                label: Text(trLang(lang, 'E-sign Contract', 'अनुबंध ई-साइन करें', 'करार ई-साइन करा')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: widget.accent,
                  textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          if (_done != null) ...[
            const SizedBox(height: 8),
            Text(_done!, style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF047857))),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE11D48), fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _busy
                ? null
                : () {
                    Navigator.pop(context);
                    // Defer: callers like the owner's _openThread reject a
                    // re-entry while their busy guard is still set — run the
                    // retry after this sheet's await has unwound.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) widget.onRetry?.call();
                    });
                  },
            icon: const Icon(Icons.forum_outlined, size: 14),
            label: Text(trLang(lang, 'Retry Chat', 'चैट पुनः खोलें', 'चॅट पुन्हा उघडा')),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
