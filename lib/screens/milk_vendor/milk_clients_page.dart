// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Clients
// Web parity: /milkSeller/vendor/clients — client list with pause/resume/
// deactivate pills, add/edit form, per-client calendar (green delivered /
// rose missed dots). API: MV4-MV6.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkClientsPage extends StatefulWidget {
  final String lang;
  const MilkClientsPage({super.key, this.lang = 'en'});

  @override
  State<MilkClientsPage> createState() => _MilkClientsPageState();
}

class _MilkClientsPageState extends State<MilkClientsPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final clients = await ApiService.getMilkClients();
    if (!mounted) return;
    setState(() {
      _clients = clients;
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
            ),
          ),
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
              IconButton(
                onPressed: _busyId == id ? null : () => _showClientForm(existing: c),
                icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF64748B)),
              ),
              if (status == 'active')
                TextButton(
                  onPressed: _busyId == id
                      ? null
                      : () => _act(id, () => ApiService.milkClientAction(id, 'pause'),
                          trLang(widget.lang, 'Client paused.', 'ग्राहक रुका।', 'ग्राहक थांबवले.'), const Color(0xFFB45309)),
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

  void _showClientForm({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: strOf(existing ?? {}, ['name']));
    final phoneCtrl = TextEditingController(text: strOf(existing ?? {}, ['phone']));
    final qtyCtrl = TextEditingController(
        text: numOf(existing ?? {}, ['defaultLiters', 'defaultQuantityLiters'])?.toString() ?? '');
    var milkType = strOf(existing ?? {}, ['milkType'], 'Cow');
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isEdit ? trLang(widget.lang, 'Edit client', 'ग्राहक संपादित', 'ग्राहक सुधारा')
                   : trLang(widget.lang, 'Add client', 'ग्राहक जोड़ें', 'ग्राहक जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Name *', 'नाम *', 'नाव *'),
                      icon: Icons.person_outline_rounded),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Phone', 'फ़ोन', 'फोन'),
                      icon: Icons.phone_outlined),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: milkType,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Milk type', 'दूध प्रकार', 'दूध प्रकार')),
                  items: ['Cow', 'Buffalo', 'Mixed']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => milkType = v ?? milkType,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(
                    trLang(widget.lang, 'Default litres/day', 'डिफ़ॉल्ट लीटर/दिन', 'डिफॉल्ट लिटर/दिवस'),
                    icon: Icons.water_drop_outlined,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter the name.', 'नाम दर्ज करें।', 'नाव टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final payload = <String, dynamic>{
                          'name': nameCtrl.text.trim(),
                          'milkType': milkType,
                        };
                        if (phoneCtrl.text.trim().isNotEmpty) payload['phone'] = phoneCtrl.text.trim();
                        final q = num.tryParse(qtyCtrl.text.trim());
                        if (q != null) payload['defaultLiters'] = q;
                        await ApiService.saveMilkClient(
                          payload,
                          clientId: isEdit ? strOf(existing, ['id', 'clientId']) : null,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, isEdit ? 'Save' : 'Add', isEdit ? 'सहेजें' : 'जोड़ें', isEdit ? 'जतन करा' : 'जोडा')),
            ),
          ],
        ),
      ),
    );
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
