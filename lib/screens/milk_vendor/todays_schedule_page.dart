// ==========================================================================
// MILK VENDOR PAGE (docs/09) — Todays Schedule (verbatim web label)
// Web parity: /milkSeller/vendor — the daily delivery run: client punch
// rows (milk-type chip + litre stepper), one-tap row save, and the
// idempotent "Save Day →" bulk CTA (POST /v1/milk-vendor/deliveries/bulk).
// API: GET /today (MV1), bulk save + per-row POST /deliveries (MV7-MV9).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class TodaysSchedulePage extends StatefulWidget {
  final String lang;
  const TodaysSchedulePage({super.key, this.lang = 'en'});

  @override
  State<TodaysSchedulePage> createState() => _TodaysSchedulePageState();
}

class _TodaysSchedulePageState extends State<TodaysSchedulePage> {
  static const Color _accent = Color(0xFFC68A00);

  bool _loading = true;
  List<Map<String, dynamic>> _clients = [];
  final Map<String, double> _litres = {};
  final Set<String> _saved = {};
  String? _busyId;
  bool _savingDay = false;

  String _todayDate() => DateTime.now().toIso8601String().substring(0, 10);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getMilkClients(),
      ApiService.getMilkToday(),
    ]);
    if (!mounted) return;
    final clients = results[0] as List<Map<String, dynamic>>;
    final today = results[1] as Map<String, dynamic>;
    final delivered = <Map<String, dynamic>>[
      if (today['deliveries'] is List)
        ...(today['deliveries'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      if (today['data'] is List)
        ...(today['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
    ];
    setState(() {
      _clients = clients.where((c) => c['status']?.toString() != 'paused').toList();
      for (final c in _clients) {
        final id = strOf(c, ['id', 'clientId']);
        final done = delivered.where((d) => strOf(d, ['clientId']) == id).toList();
        if (done.isNotEmpty) {
          _litres[id] = numOf(done.first, ['liters', 'litres'])?.toDouble() ?? 0;
          _saved.add(id);
        } else {
          _litres[id] = numOf(c, ['defaultLiters', 'defaultQuantityLiters'])?.toDouble() ?? 0;
        }
      }
      _loading = false;
    });
  }

  Future<void> _saveRow(String clientId) async {
    final liters = _litres[clientId] ?? 0;
    setState(() => _busyId = clientId);
    try {
      await ApiService.addMilkDelivery({
        'clientId': clientId,
        'date': _todayDate(),
        'liters': liters,
      });
      if (mounted) {
        setState(() => _saved.add(clientId));
        farmerToast(
          context,
          trLang(widget.lang, 'Delivery saved.', 'डिलीवरी सहेजी गई।', 'डिलिव्हरी जतन झाली.'),
          _accent,
        );
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _saveDay() async {
    final entries = _clients
        .where((c) => !_saved.contains(strOf(c, ['id', 'clientId'])))
        .map((c) => {
              'clientId': strOf(c, ['id', 'clientId']),
              'liters': _litres[strOf(c, ['id', 'clientId'])] ?? 0,
            })
        .toList();
    if (entries.isEmpty) {
      farmerToast(
        context,
        trLang(widget.lang, 'All deliveries already saved.', 'सभी डिलीवरी पहले से सहेजी गईं।', 'सर्व डिलिव्हरी आधीच जतन.'),
        _accent,
      );
      return;
    }
    setState(() => _savingDay = true);
    try {
      await ApiService.bulkSaveMilkDeliveries(entries, date: _todayDate());
      if (mounted) {
        setState(() {
          for (final c in _clients) {
            _saved.add(strOf(c, ['id', 'clientId']));
          }
        });
        farmerToast(
          context,
          trLang(widget.lang, 'Day saved (${entries.length} deliveries).',
              'दिन सहेजा गया (${entries.length} डिलीवरी।)', 'दिवस जतन झाला (${entries.length} डिलिव्हरी.)'),
          const Color(0xFF047857),
        );
      }
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _savingDay = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final savedCount = _saved.length;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _accent))
                : RefreshIndicator(
                    onRefresh: _load,
                    color: _accent,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      child: Column(
                        children: [
                          if (_clients.isEmpty)
                            farmerEmptyState(
                              Icons.water_drop_outlined,
                              trLang(widget.lang, 'No clients yet', 'अभी कोई ग्राहक नहीं', 'अजून कोणतेही ग्राहक नाही'),
                              trLang(widget.lang, 'Add clients from the Clients page — today’s run builds from them.',
                                  'ग्राहक पेज से ग्राहक जोड़ें — आज की रन उन्हीं से बनेगी।', 'ग्राहक पेजवरून ग्राहक जोडा — आजची रन त्यांतूनच बनेल.'),
                              _accent,
                            )
                          else ...[
                            for (final c in _clients) _buildClientRow(c),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF047857),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                onPressed: _savingDay ? null : _saveDay,
                                icon: _savingDay
                                    ? const SizedBox(
                                        width: 18, height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Icon(Icons.save_rounded, size: 18),
                                label: Text(
                                  trLang(widget.lang, 'Save Day → ($savedCount/${_clients.length})',
                                      'दिन सहेजें → ($savedCount/${_clients.length})', 'दिवस जतन करा → ($savedCount/${_clients.length})'),
                                  style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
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
                child: const Icon(Icons.event_note_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Todays Schedule', 'आज की सूची', 'आजची यादी'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      _todayDate(),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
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

  Widget _buildClientRow(Map<String, dynamic> c) {
    final id = strOf(c, ['id', 'clientId']);
    final name = strOf(c, ['name'], '—');
    final milkType = strOf(c, ['milkType', 'productName', 'defaultProduct'], 'Cow');
    final isSaved = _saved.contains(id);
    final liters = _litres[id] ?? 0;

    return farmerCard(
      borderColor: isSaved ? const Color(0xFFA5D6A7) : _accent.withValues(alpha: 0.25),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: const Color(0xFFFFF8E1),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: _accent),
            ),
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
                farmerStatusChip(
                  milkType.isEmpty ? 'Cow' : milkType,
                  const Color(0xFF1D4ED8),
                ),
              ],
            ),
          ),
          _stepper(id, liters),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isSaved ? const Color(0xFF047857) : _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
            ),
            onPressed: (_busyId == id || isSaved) ? null : () => _saveRow(id),
            child: Text(
              isSaved ? '✓' : trLang(widget.lang, 'Save', 'सहेजें', 'जतन'),
              style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepper(String clientId, double liters) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => setState(() => _litres[clientId] = ((liters - 0.5) * 2).clamp(0, 100) / 2),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 26, height: 26,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _accent.withValues(alpha: 0.4)),
            ),
            child: Icon(Icons.remove_rounded, size: 15, color: _accent),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            liters.toStringAsFixed(1),
            style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
          ),
        ),
        InkWell(
          onTap: () => setState(() => _litres[clientId] = ((liters + 0.5) * 2).clamp(0, 100) / 2),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 26, height: 26,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _accent.withValues(alpha: 0.4)),
            ),
            child: Icon(Icons.add_rounded, size: 15, color: _accent),
          ),
        ),
      ],
    );
  }
}
