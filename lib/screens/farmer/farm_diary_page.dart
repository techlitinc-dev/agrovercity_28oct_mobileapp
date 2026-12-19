// ==========================================================================
// FARMER PAGE (docs/02) — Farm Diary (P&L & cashbook)
// Web parity: FarmDiaryView (`/farmer/diary`) — P&L summary cards
// (GET /v1/diary/analytics/summary), recent entries (GET /v1/diary/entries),
// Add Diary Entry dialog (POST /v1/diary/entries), delete
// (DELETE /v1/diary/entries/{id}).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import 'farmer_page_common.dart';
import '../../widgets/media_picker_sheet.dart';

class FarmDiaryPage extends StatefulWidget {
  final String lang;
  const FarmDiaryPage({super.key, this.lang = 'en'});

  @override
  State<FarmDiaryPage> createState() => _FarmDiaryPageState();
}

class _FarmDiaryPageState extends State<FarmDiaryPage> {
  static const Color _teal = Color(0xFF0F766E);

  bool _isLoading = true;
  Map<String, dynamic> _totals = {};
  List<Map<String, dynamic>> _entries = [];
  String? _busyId;

  // Web FarmDiaryView ENTRY_TYPES / CATEGORIES_BY_TYPE
  static const Map<String, String> _entryTypes = {
    'expense': 'Expense (खर्च)',
    'income': 'Income (कमाई)',
    'farmActivity': 'Farm Activity (काम)',
    'transport': 'Transport (वाहतूक)',
    'equipment': 'Equipment (यंत्र)',
    'lesson': 'Lesson (शिक्षण)',
    'order': 'Order (ऑर्डर)',
    'household': 'Household (घर)',
  };
  static const Map<String, List<String>> _categoriesByType = {
    'income': ['Crop Sale', 'Subsidy', 'Seeds', 'Fertilizers', 'Pesticides', 'Labor', 'Diesel/Machinery', 'Other'],
    'expense': ['Seeds', 'Fertilizers', 'Pesticides', 'Labor', 'Diesel/Machinery', 'Crop Sale', 'Subsidy', 'Other'],
    'farmActivity': ['Sowing', 'Weeding', 'Irrigation', 'Harvesting', 'Spraying', 'Other'],
    'transport': ['Freight', 'Booking', 'Other'],
    'equipment': ['Rent', 'Maintenance', 'Fuel', 'Other'],
    'lesson': ['Course', 'Workshop', 'Other'],
    'order': ['Advance', 'Delivery', 'Other'],
    'household': ['Groceries', 'Health', 'Education', 'Other'],
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final summary = await ApiService.getDiarySummary();
    final entries = await ApiService.getDiaryEntries();
    entries.sort((a, b) => strOf(b, ['date', 'createdAt']).compareTo(strOf(a, ['date', 'createdAt'])));
    if (mounted) {
      setState(() {
        _totals = summary['totals'] is Map
            ? Map<String, dynamic>.from(summary['totals'] as Map)
            : {};
        _entries = entries;
        _isLoading = false;
      });
    }
  }

  String _t({required String en, required String hi, required String mr}) {
    if (widget.lang == 'hi') return hi;
    if (widget.lang == 'mr') return mr;
    return en;
  }

  num _total(String key) => _totals[key] is num ? _totals[key] as num : 0;

  Future<void> _deleteEntry(Map<String, dynamic> entry) async {
    final id = strOf(entry, ['id', 'entryId']);
    if (id.isEmpty) return;
    setState(() => _busyId = id);
    final ok = await ApiService.deleteDiaryEntry(id);
    if (mounted) {
      setState(() {
        _busyId = null;
        if (ok) _entries.removeWhere((e) => strOf(e, ['id', 'entryId']) == id);
      });
      farmerToast(
        context,
        ok
            ? _t(en: 'Diary entry deleted.', hi: 'डायरी प्रविष्टि हटाई गई।', mr: 'डायरी नोंद हटवली.')
            : _t(en: 'Could not delete the entry.', hi: 'प्रविष्टि हटाई नहीं जा सकी।', mr: 'नोंद हटवता आली नाही.'),
        ok ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
      );
      if (ok) _load();
    }
  }

  void _showAddEntryDialog([Map<String, dynamic>? existing]) {
    final editing = existing != null;
    String type = editing ? strOf(existing, ['type'], 'expense') : 'expense';
    if (!_entryTypes.containsKey(type)) type = 'expense';
    String category = strOf(existing ?? {}, ['category'],
        _categoriesByType[type]!.first);
    String tradeType = strOf(existing ?? {}, ['tradeType'], 'buy');
    final titleCtrl = TextEditingController(text: strOf(existing ?? {}, ['title']));
    final cropCtrl = TextEditingController(text: strOf(existing ?? {}, ['cropName', 'crop']));
    final partyCtrl = TextEditingController(text: strOf(existing ?? {}, ['party']));
    final amountCtrl = TextEditingController(
        text: existing != null && existing['amount'] is num
            ? '${(existing['amount'] as num).round()}'
            : '2500');
    final notesCtrl = TextEditingController(text: strOf(existing ?? {}, ['notes']));
    DateTime date = DateTime.tryParse(strOf(existing ?? {}, ['date'])) ?? DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final isTrade = type == 'income' || type == 'expense';
          final showCrop = isTrade || type == 'farmActivity';
          final cats = _categoriesByType[type] ?? const ['Other'];
          if (!cats.contains(category)) category = cats.first;

          InputDecoration deco(String label) => farmerInputDeco(label);

          return AlertDialog(
            title: Text(
              editing
                  ? _t(en: 'Edit Diary Entry', hi: 'डायरी प्रविष्टि संपादित करें', mr: 'डायरी नोंद संपादित करा')
                  : _t(en: 'Add Diary Entry', hi: 'डायरी प्रविष्टि जोड़ें', mr: 'डायरी नोंद जोडा'),
              style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: deco(_t(en: 'Entry Type', hi: 'प्रविष्टि प्रकार', mr: 'नोंद प्रकार')),
                    items: _entryTypes.entries
                        .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: GoogleFonts.inter(fontSize: 12.5))))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setDlg(() {
                        type = v;
                        tradeType = v == 'income' ? 'sell' : 'buy';
                        category = (_categoriesByType[v] ?? const ['Other']).first;
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: deco(_t(en: 'Category', hi: 'श्रेणी', mr: 'श्रेणी')),
                    items: cats
                        .map((c) => DropdownMenuItem(value: c, child: Text(c, style: GoogleFonts.inter(fontSize: 12.5))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => category = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: deco(_t(en: 'Title', hi: 'शीर्षक', mr: 'शीर्षक')),
                    style: GoogleFonts.inter(fontSize: 13),
                  ),
                  if (showCrop) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: cropCtrl,
                      decoration: deco(_t(en: 'Crop (optional)', hi: 'फसल (वैकल्पिक)', mr: 'पीक (परिघात)')),
                      style: GoogleFonts.inter(fontSize: 13),
                    ),
                  ],
                  if (isTrade) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: partyCtrl,
                      decoration: deco(_t(en: 'Party / Buyer-Seller', hi: 'पार्टी / खरीदार-विक्रेता', mr: 'पार्टी / खरेदीदार-विक्रेता')),
                      style: GoogleFonts.inter(fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: deco(_t(en: 'Amount (₹)', hi: 'राशि (₹)', mr: 'रक्कम (₹)')),
                    style: GoogleFonts.inter(fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setDlg(() => date = picked);
                    },
                    child: InputDecorator(
                      decoration: deco(_t(en: 'Date', hi: 'तारीख', mr: 'तारीख')),
                      child: Text(
                        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
                        style: GoogleFonts.inter(fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    decoration: deco(_t(en: 'Notes / Purpose', hi: 'नोट्स / उद्देश्य', mr: 'टीप / उद्देश')),
                    style: GoogleFonts.inter(fontSize: 13),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_t(en: 'Cancel', hi: 'रद्द', mr: 'रद्द करा')),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                  final payload = <String, dynamic>{
                    'title': titleCtrl.text.trim().isEmpty ? category : titleCtrl.text.trim(),
                    'category': category,
                    'type': type,
                    'amount': amount,
                    'date': '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
                    if (showCrop && cropCtrl.text.trim().isNotEmpty) 'cropName': cropCtrl.text.trim(),
                    if (isTrade) 'tradeType': tradeType,
                    if (isTrade && partyCtrl.text.trim().isNotEmpty) 'party': partyCtrl.text.trim(),
                    if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                  };
                  Navigator.pop(ctx);
                  try {
                    if (editing) {
                      final ok = await ApiService.updateDiaryEntry(
                          strOf(existing, ['id', 'entryId']), payload);
                      if (!ok) throw ApiException('Could not update the entry');
                    } else {
                      await ApiService.createDiaryEntry(payload);
                    }
                    if (mounted) {
                      farmerToast(
                        context,
                        _t(en: 'Entry saved to farm diary.', hi: 'प्रविष्टि फार्म डायरी में सहेजी गई।', mr: 'नोंद शेत डायरीत जतन झाली.'),
                        const Color(0xFF16A34A),
                      );
                      _load();
                    }
                  } on ApiException catch (e) {
                    if (mounted) {
                      farmerToast(context, e.message, const Color(0xFFDC2626));
                    }
                  }
                },
                child: Text(_t(en: 'Save Entry', hi: 'सहेजें', mr: 'जतन करा')),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: _t(en: 'My Diary (माझी डायरी)', hi: 'मेरी डायरी (My Diary)', mr: 'माझी डायरी (My Diary)'),
      subtitle: _t(
        en: 'Profit & Loss and cashbook',
        hi: 'लाभ-हानि व कैशबुक',
        mr: 'नफा-तोटा व कॅशबुक',
      ),
      icon: Icons.menu_book_rounded,
      iconColor: _teal,
      child: _isLoading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(color: _teal),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // P&L summary — web: Total Crop Income / Total Farm Expenses / Net Farm Profit
                Row(
                  children: [
                    Expanded(
                      child: _summaryCard(
                        _t(en: 'Total Crop Income', hi: 'कुल फसल आय', mr: 'एकूण पीक उत्पन्न'),
                        _total('income'),
                        const Color(0xFF16A34A),
                        _t(en: 'From produce sales & subsidies', hi: 'उत्पाद बिक्री व सब्सिडी से', mr: 'माल विक्री व सबसिडीतून'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _summaryCard(
                        _t(en: 'Total Farm Expenses', hi: 'कुल खेत खर्च', mr: 'एकूण शेत खर्च'),
                        _total('expense'),
                        const Color(0xFFDC2626),
                        _t(en: 'Seeds, diesel, labor & chemicals', hi: 'बीज, डीज़ल, मज़दूरी व रसायन', mr: 'बियाणे, डिझेल, कामगार व रसायने'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                farmerCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _t(en: 'Net Farm Profit (P&L)', hi: 'शुद्ध खेत लाभ (P&L)', mr: 'निव्वळ शेत नफा (P&L)'),
                              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF64748B)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '₹${_total('net').round()}',
                              style: GoogleFonts.inter(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: _total('net') >= 0 ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _showAddEntryDialog,
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: Text(_t(en: 'Add Diary Entry', hi: 'प्रविष्टि जोड़ें', mr: 'नोंद जोडा')),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _teal,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          textStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _t(en: 'Recent Diary Entries', hi: 'हालिया डायरी प्रविष्टियाँ', mr: 'अलीकडील डायरी नोंदी'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
                ),
                const SizedBox(height: 8),
                if (_entries.isEmpty)
                  farmerCard(
                    child: farmerEmptyState(
                      Icons.menu_book_rounded,
                      _t(en: 'No diary entries yet', hi: 'अभी कोई डायरी प्रविष्टि नहीं', mr: 'अजून कोणतीही डायरी नोंद नाही'),
                      _t(en: 'Add your first record.', hi: 'अपनी पहली प्रविष्टि जोड़ें।', mr: 'तुमची पहिली नोंद जोडा.'),
                      _teal,
                    ),
                  )
                else
                  ..._entries.map((e) => _entryCard(e)),
              ],
            ),
    );
  }

  Widget _summaryCard(String label, num value, Color color, String hint) {
    return farmerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF64748B))),
          const SizedBox(height: 4),
          Text('₹${value.round()}', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(hint, style: GoogleFonts.inter(fontSize: 8.5, color: const Color(0xFF94A3B8))),
        ],
      ),
    );
  }

  /// Web `handlePhotoUpload` — upload → POST /v1/diary/entries/{id}/photos.
  Future<void> _attachPhoto(Map<String, dynamic> e) async {
    final id = strOf(e, ['id', 'entryId']);
    // 2026-12-19: both options — system camera or gallery.
    final picked = await pickImageWithSource(context);
    if (picked == null) return;
    setState(() => _busyId = id);
    try {
      final bytes = await picked.readAsBytes();
      final url = await ApiService.uploadAvatarImage(bytes: bytes, filename: picked.name);
      final ok = await ApiService.addDiaryEntryPhotos(id, [url]);
      if (mounted) {
        farmerToast(
          context,
          ok
              ? _t(en: 'Photo attached to entry #$id.', hi: 'प्रविष्टि #$id से फोटो जोड़ा गया।', mr: 'नोंद #$id ला फोटो जोडला.')
              : _t(en: 'Could not attach the photo.', hi: 'फोटो नहीं जोड़ा जा सका।', mr: 'फोटो जोडता आला नाही.'),
          ok ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
        );
      }
      if (ok) await _load();
    } on ApiException catch (err) {
      if (mounted) farmerToast(context, err.message, const Color(0xFFDC2626));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget _entryCard(Map<String, dynamic> e) {
    final id = strOf(e, ['id', 'entryId']);
    final type = strOf(e, ['type']);
    final isIncome = type == 'income';
    final amount = e['amount'] is num ? e['amount'] as num : 0;
    final crop = strOf(e, ['cropName', 'crop']);
    final notes = strOf(e, ['notes']);
    final busy = _busyId == id;

    return farmerCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (isIncome ? const Color(0xFF16A34A) : const Color(0xFFDC2626)).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 16,
              color: isIncome ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strOf(e, ['title'], strOf(e, ['category'], 'Entry')), style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
                const SizedBox(height: 2),
                Text(
                  [
                    strOf(e, ['date']),
                    strOf(e, ['category']),
                    _entryTypes[type] ?? type,
                    if (crop.isNotEmpty) crop,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
                ),
                if (notes.isNotEmpty)
                  Text(notes, style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8), height: 1.3)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isIncome ? '+' : '−'}₹${amount.round()}',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: isIncome ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                ),
              ),
              const SizedBox(height: 4),
              busy
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF94A3B8)))
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => _attachPhoto(e),
                          tooltip: 'Attach photo',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                          icon: const Icon(Icons.add_a_photo_outlined, size: 15, color: Color(0xFF94A3B8)),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => _showAddEntryDialog(e),
                          tooltip: 'Edit entry',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                          icon: const Icon(Icons.edit_outlined, size: 15, color: Color(0xFF94A3B8)),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => _deleteEntry(e),
                          tooltip: 'Delete entry',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                          icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
            ],
          ),
        ],
      ),
    );
  }
}
