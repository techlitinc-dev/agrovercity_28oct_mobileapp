// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Clients
// Web parity: /milkSeller/vendor/clients — client list with pause/resume/
// deactivate pills, add/edit form, per-client calendar (green delivered /
// rose missed dots) and the per-client History sheet (2026-12-19 user
// request — timeline from createdAt + pauseRanges, activity from the
// clientId-filtered deliveries/bills/payments feeds). API: MV4-MV6.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../widgets/load_error_state.dart';
import '../farmer/farmer_page_common.dart';
import 'client_form_sheet.dart';
import 'client_history_sheet.dart';

class MilkClientsPage extends StatefulWidget {
  final String lang;

  /// When true, renders only the list body + Add-client action (no Scaffold,
  /// header or FAB) so the page can live as a tab inside the Vendor Desk.
  final bool embedded;
  const MilkClientsPage({super.key, this.lang = 'en', this.embedded = false});

  @override
  State<MilkClientsPage> createState() => _MilkClientsPageState();
}

class _MilkClientsPageState extends State<MilkClientsPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  String? _busyId;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final clients = await ApiService.getMilkClients();
    if (!mounted) return;
    setState(() {
      _clients = clients;
      _loadError = ApiService.lastLoadError(ApiService.tagMilkClients);
      _loading = false;
    });
  }

  Future<void> _act(String id, Future<void> Function() call, String msg, Color color) async {
    setState(() => _busyId = id);
    try {
      await call();
      if (mounted) farmerToast(context, msg, color);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = RefreshIndicator(
      onRefresh: _load,
      color: _accent,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        child: _loading
            ? const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator(color: _accent)),
              )
            : _loadError != null && _clients.isEmpty
                ? LoadErrorState(
                    message: _loadError!,
                    onRetry: _load,
                    retryLabel: trLang(widget.lang, 'Retry', 'पुनः प्रयास', 'पुन्हा प्रयत्न'),
                  )
                : _clients.isEmpty
                    ? farmerEmptyState(
                        Icons.people_alt_outlined,
                        trLang(widget.lang, 'No clients yet', 'अभी कोई ग्राहक नहीं', 'अजून कोणतेही ग्राहक नाही'),
                        trLang(widget.lang, 'Add the households you deliver milk to.',
                            'अपने दूध के ग्राहक जोड़ें।', 'तुमच्या दुधाचे ग्राहक जोडा.'),
                        _accent,
                      )
                    : Column(
                        children: [
                          for (final c in _clients) _buildClientCard(c),
                        ],
                      ),
      ),
    );
    if (widget.embedded) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                onPressed: () => _showClientForm(),
                icon: const Icon(Icons.person_add_alt_rounded, size: 17),
                label: Text(
                  trLang(widget.lang, 'Add client', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(child: body),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        icon: const Icon(Icons.person_add_alt_rounded, color: Colors.white),
        label: Text(
          trLang(widget.lang, 'Add Client', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
          style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        onPressed: () => _showClientForm(),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF8D6E00), Color(0xFFC68A00), Color(0xFFDAA520)],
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
                child: const Icon(Icons.people_alt_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Clients', 'ग्राहक', 'ग्राहक'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Households on your round', 'आपके रास्ते के घर', 'तुमच्या रुटीवरील घरे'),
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

  Widget _buildClientCard(Map<String, dynamic> c) {
    final id = strOf(c, ['id', 'clientId']);
    final name = strOf(c, ['name'], '—');
    final phone = strOf(c, ['phone']);
    final milkType = strOf(c, ['milkType', 'defaultProduct'], 'Cow');
    final qty = numOf(c, ['defaultLiters', 'defaultQuantityLiters']);
    final status = strOf(c, ['status'], 'active').toLowerCase();

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFFFF8E1),
                child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: GoogleFonts.inter(
                            fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text(
                      [
                        if (phone.isNotEmpty) phone,
                        '$milkType${qty != null ? ' · ${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 1)}L' : ''}',
                        status,
                      ].join(' · '),
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => _showCalendar(id, name),
                  icon: const Icon(Icons.calendar_month_rounded, size: 15),
                  label: Text(trLang(widget.lang, 'Calendar', 'कैलेंडर', 'दिनदर्शिका'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF334155),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: _busyId == id ? null : () => ClientHistorySheet.show(context, client: c, lang: widget.lang),
                  icon: const Icon(Icons.history_rounded, size: 15),
                  label: Text(trLang(widget.lang, 'History', 'इतिहास', 'इतिहास'),
                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: _busyId == id ? null : () => _showClientForm(existing: c),
                icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF64748B)),
              ),
              if (status == 'active')
                TextButton(
                  onPressed: _busyId == id
                      ? null
                      : () => _confirmPause(c),
                  child: Text(trLang(widget.lang, 'Pause', 'रोकें', 'थांबवा'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFFB45309))),
                )
              else if (status == 'paused')
                TextButton(
                  onPressed: _busyId == id
                      ? null
                      : () => _act(id, () => ApiService.milkClientAction(id, 'resume'),
                          trLang(widget.lang, 'Client resumed.', 'ग्राहक फिरा।', 'ग्राहक सुरू.'), const Color(0xFF047857)),
                  child: Text(trLang(widget.lang, 'Resume', 'फिराएं', 'सुरू करा'),
                      style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF047857))),
                ),
              if (status != 'deactivated')
                IconButton(
                  tooltip: trLang(widget.lang, 'Deactivate', 'निष्क्रिय', 'निष्क्रिय'),
                  onPressed: _busyId == id ? null : () => _confirmDeactivate(id, name),
                  icon: Icon(Icons.block_rounded, size: 16, color: Colors.red.shade400),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Pause with an optional reason — the server stores it in
  /// pauseRanges[].reason so it shows in the client's History timeline.
  void _confirmPause(Map<String, dynamic> client) {
    final id = strOf(client, ['id', 'clientId']);
    final name = strOf(client, ['name'], '—');
    final reasonCtrl = TextEditingController();
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Pause $name?', '$name को रोकें?', '$name ला थांबवायचे?'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trLang(widget.lang, 'Deliveries stop for this client until you resume.',
                    'जब तक आप फिर शुरू न करें, इस ग्राहक की डिलीवरी बंद रहेगी।', 'तुम्ही पुन्हा सुरू करेपर्यंत या ग्राहकाची डिलिव्हरी बंद राहील.'),
                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF475569)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                    trLang(widget.lang, 'Reason (optional — shown in history)', 'कारण (वैकल्पिक — इतिहास में दिखे)', 'कारण (ऐच्छिक — इतिहासात दिसेल)')),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB45309), foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        final reason = reasonCtrl.text.trim();
                        await ApiService.milkClientAction(id, 'pause',
                            body: reason.isEmpty ? null : {'reason': reason});
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Client paused.', 'ग्राहक रुका।', 'ग्राहक थांबवले.'),
                            const Color(0xFFB45309),
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                        if (ctx.mounted) Navigator.pop(ctx);
                      }
                    },
              child: Text(trLang(widget.lang, 'Pause', 'रोकें', 'थांबवा')),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeactivate(String clientId, String name) {
    var busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Deactivate client?', 'ग्राहक निष्क्रिय करें?', 'ग्राहक निष्क्रिय करायचा?'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Text(
            trLang(widget.lang, '$name will stop appearing in your delivery round.',
                '$name आपकी डिलीवरी सूची से हट जाएगा।', '$name तुमच्या डिलिव्हरी यादीतून बाद होईल.'),
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF475569)),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.milkClientAction(clientId, 'deactivate');
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Client deactivated.', 'ग्राहक निष्क्रिय।', 'ग्राहक निष्क्रिय.'),
                            Colors.red.shade600,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (mounted) {
                          farmerToast(context, e.message, Colors.red.shade700);
                        }
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                      }
                    },
              child: Text(trLang(widget.lang, 'Deactivate', 'निष्क्रिय', 'निष्क्रिय')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showClientForm({Map<String, dynamic>? existing}) async {
    final saved = await MilkClientFormSheet.show(context, lang: widget.lang, existing: existing);
    if (saved) await _load();
  }

  void _showCalendar(String clientId, String name) async {
    setState(() => _busyId = clientId);
    try {
      final days = await ApiService.getMilkClientCalendar(clientId);
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${trLang(widget.lang, 'Delivery calendar', 'डिलीवरी कैलेंडर', 'डिलिव्हरी दिनदर्शिका')} — $name',
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
              ),
              const Divider(height: 20),
              if (days.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    trLang(widget.lang, 'No delivery days recorded yet.', 'अभी कोई डिलीवरी दिन नहीं।',
                        'अजून कोणतेही डिलिव्हरी दिवस नाही.'),
                    style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF64748B)),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in days.take(31))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: d['delivered'] == true || d['status'] == 'delivered'
                              ? const Color(0xFFE8F5E9)
                              : const Color(0xFFFCEEEF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: d['delivered'] == true || d['status'] == 'delivered'
                                ? const Color(0xFFA5D6A7)
                                : const Color(0xFFF5B6BC),
                          ),
                        ),
                        child: Text(
                          strOf(d, ['date', 'day'], '—'),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: d['delivered'] == true || d['status'] == 'delivered'
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }
}
