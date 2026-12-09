// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Punch Sheet
// Web parity: /milkSeller/punch — daily delivery punching with corrections.
// Date picker, per-date delivery rows, litre edits with a MANDATORY reason
// (PATCH correction, amber "Corrected" pill). API: MV7-MV9.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkPunchSheetPage extends StatefulWidget {
  final String lang;
  const MilkPunchSheetPage({super.key, this.lang = 'en'});

  @override
  State<MilkPunchSheetPage> createState() => _MilkPunchSheetPageState();
}

class _MilkPunchSheetPageState extends State<MilkPunchSheetPage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _deliveries = [];
  late String _date;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now().toIso8601String().substring(0, 10);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getMilkClients(),
      ApiService.getMilkDeliveries(date: _date),
    ]);
    if (!mounted) return;
    setState(() {
      _clients = results[0];
      _deliveries = results[1];
      _loading = false;
    });
  }

  Map<String, Map<String, dynamic>> get _byClient => {
        for (final d in _deliveries) strOf(d, ['clientId']): d,
      };

  Future<void> _shiftDate(int delta) async {
    final d = DateTime.parse(_date).add(Duration(days: delta));
    _date = d.toIso8601String().substring(0, 10);
    await _load();
  }

  Future<void> _correct(Map<String, dynamic> delivery) async {
    final id = strOf(delivery, ['id', 'deliveryId', 'entryId']);
    final current = numOf(delivery, ['liters', 'litres']) ?? 0;
    final litresCtrl = TextEditingController(text: current.toStringAsFixed(1));
    final reasonCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Correct entry', 'प्रविष्टि सुधारें', 'नोंद सुधारा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: litresCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Litres *', 'लीटर *', 'लिटर *'),
                    icon: Icons.water_drop_outlined),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Reason (required) *', 'कारण (आवश्यक) *', 'कारण (आवश्यक) *'),
                  hint: trLang(widget.lang, 'Measured again at delivery…', 'डिलीवरी पर फिर मापा…', 'डिलिव्हरीवर पुन्हा मोजले…'),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
            ],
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
                      final liters = num.tryParse(litresCtrl.text.trim());
                      if (liters == null || liters < 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter valid litres.', 'मान्य लीटर दर्ज करें।', 'वैध लिटर टाका.'));
                        return;
                      }
                      if (reasonCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'A reason is mandatory for corrections.', 'सुधार के लिए कारण आवश्यक है।', 'दुरुस्तीसाठी कारण आवश्यक आहे.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.correctMilkDelivery(id, {
                          'liters': liters,
                          'reason': reasonCtrl.text.trim(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Entry corrected.', 'प्रविष्टि सुधारी।', 'नोंद सुधारली.'),
                            _accent,
                          );
                        }
                        await _load();
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(trLang(widget.lang, 'Correct', 'सुधारें', 'सुधारा')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _shiftDate(-1),
                  icon: const Icon(Icons.chevron_left_rounded, color: _accent),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      _date,
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _shiftDate(1),
                  icon: const Icon(Icons.chevron_right_rounded, color: _accent),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : RefreshIndicator(
                    onRefresh: _load,
                    color: _accent,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      child: _clients.isEmpty
                          ? farmerEmptyState(
                              Icons.edit_note_rounded,
                              trLang(widget.lang, 'No clients yet', 'अभी कोई ग्राहक नहीं', 'अजून कोणतेही ग्राहक नाही'),
                              trLang(widget.lang, 'Add clients first — the punch sheet tracks their daily litres.',
                                  'पहले ग्राहक जोड़ें — पंच शीट रोज़ के लीटर ट्रैक करती है।', 'आधी ग्राहक जोडा — पंच शीट दररोजचे लिटर ट्रॅक करते.'),
                              _accent,
                            )
                          : Column(
                              children: [
                                for (final c in _clients) _buildRow(c),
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
                child: const Icon(Icons.edit_note_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Punch Sheet', 'पंच शीट', 'पंच शीट'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Daily delivery punching', 'रोज़ की डिलीवरी पंचिंग', 'दररोजची डिलिव्हरी पंचिंग'),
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

  Widget _buildRow(Map<String, dynamic> c) {
    final clientId = strOf(c, ['id', 'clientId']);
    final name = strOf(c, ['name'], '—');
    final d = _byClient[clientId];
    final liters = d != null ? (numOf(d, ['liters', 'litres']) ?? 0) : null;
    final corrected = d?['corrected'] == true || d?['isCorrected'] == true;
    final deliveryId = strOf(d ?? {}, ['id', 'deliveryId', 'entryId']);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Row(
                  children: [
                    Text(
                      liters != null
                          ? '${liters.toStringAsFixed(liters % 1 == 0 ? 0 : 1)}${trLang(widget.lang, 'L delivered', 'ली डिलीवर्ड', 'लि डिलिव्हर')}'
                          : trLang(widget.lang, 'Not delivered', 'नहीं पहुंची', 'पोहचली नाही'),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: liters != null ? const Color(0xFF047857) : const Color(0xFF94A3B8),
                      ),
                    ),
                    if (corrected) ...[
                      const SizedBox(width: 6),
                      farmerStatusChip(
                        trLang(widget.lang, 'Corrected', 'सुधारा', 'सुधारले'),
                        const Color(0xFFB45309),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (d != null)
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              onPressed: _busyId == deliveryId ? null : () => _correct(d),
              child: Text(trLang(widget.lang, 'Correct', 'सुधारें', 'सुधारा'),
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}
