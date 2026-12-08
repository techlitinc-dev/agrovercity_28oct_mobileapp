// ==========================================================================
// EQUIPMENT OWNER PAGE (docs/08) — Equipment Schedule
// Web parity: /equipment/availability — availability calendar per machine:
// slot day chips (green booked / grey open). API: GET /v1/equipment/{id}/slots
// (reuses the farmer module's getEquipmentSlots) + fleet picker (E4, E7).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class EquipmentSchedulePage extends StatefulWidget {
  final String? machineId;
  final String? machineName;
  final String lang;
  const EquipmentSchedulePage({super.key, this.machineId, this.machineName, this.lang = 'en'});

  @override
  State<EquipmentSchedulePage> createState() => _EquipmentSchedulePageState();
}

class _EquipmentSchedulePageState extends State<EquipmentSchedulePage> {
  static const Color _accent = Color(0xFF7B1FA2);

  bool _loading = true;
  List<Map<String, dynamic>> _fleet = [];
  List<Map<String, dynamic>> _slots = [];
  String? _selectedId;
  String _selectedName = '';

  @override
  void initState() {
    super.initState();
    _selectedId = widget.machineId;
    _selectedName = widget.machineName ?? '';
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final fleet = await ApiService.getEquipmentFleet();
    if (!mounted) return;
    var id = _selectedId;
    if (id == null && fleet.isNotEmpty) {
      id = strOf(fleet.first, ['id', 'equipmentId']);
      _selectedName = strOf(fleet.first, ['name', 'model'], '—');
    }
    List<Map<String, dynamic>> slots = [];
    if (id != null && id.isNotEmpty) {
      slots = await ApiService.getEquipmentSlots(id);
    }
    if (!mounted) return;
    setState(() {
      _fleet = fleet;
      _selectedId = id;
      _slots = slots;
      _loading = false;
    });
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
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_fleet.isNotEmpty)
                            farmerCard(
                              child: DropdownButtonFormField<String>(
                                initialValue: _selectedId,
                                decoration: farmerInputDeco(
                                  trLang(widget.lang, 'Machine', 'मशीन', 'यंत्र'),
                                ),
                                items: [
                                  for (final m in _fleet)
                                    DropdownMenuItem(
                                      value: strOf(m, ['id', 'equipmentId']),
                                      child: Text(strOf(m, ['name', 'model'], '—'),
                                          style: GoogleFonts.inter(fontSize: 12)),
                                    ),
                                ],
                                onChanged: (v) async {
                                  if (v == null) return;
                                  setState(() => _selectedId = v);
                                  await _load();
                                },
                              ),
                            ),
                          if (_selectedName.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '${trLang(widget.lang, 'Schedule for', 'अनुसूची:', 'वेळापत्रक:')} $_selectedName',
                                style: GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                              ),
                            ),
                          if (_slots.isEmpty)
                            farmerEmptyState(
                              Icons.calendar_month_outlined,
                              trLang(widget.lang, 'No slots defined', 'कोई स्लॉट नहीं', 'कोणतेही स्लॉट नाही'),
                              trLang(
                                widget.lang,
                                'Booked and open slots for the selected machine appear here.',
                                'चयनित मशीन के स्लॉट यहाँ दिखेंगे।',
                                'निवडलेल्या यंत्राचे स्लॉट येथे दिसतील.',
                              ),
                              _accent,
                            )
                          else
                            for (final s in _slots) _buildSlotCard(s),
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
          colors: [Color(0xFF6A1B9A), Color(0xFF7B1FA2), Color(0xFF8E24AA)],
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
                child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Equipment Schedule', 'उपकरण अनुसूची', 'यंत्र वेळापत्रक'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Availability calendar', 'उपलब्धता कैलेंडर', 'उपलब्धता दिनदर्शिका'),
                      style: GoogleFonts.inter(
                          fontSize: 11, color: Colors.white.withValues(alpha: 0.85)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: Color(0xFF00E676), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    Text('Live',
                        style: GoogleFonts.inter(
                            fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlotCard(Map<String, dynamic> s) {
    final date = strOf(s, ['date', 'day', 'slotDate'], '—');
    final from = strOf(s, ['fromTime', 'startTime', 'from']);
    final to = strOf(s, ['toTime', 'endTime', 'to']);
    final booked = s['booked'] == true || s['isBooked'] == true ||
        strOf(s, ['status']).toLowerCase() == 'booked';
    final bookedBy = strOf(s, ['bookedBy', 'farmerName', 'customerName']);

    return farmerCard(
      borderColor: booked ? const Color(0xFFA5D6A7) : const Color(0xFFE2E8F0),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: booked ? const Color(0xFFE8F5E9) : const Color(0xFFF3E5F5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              booked ? Icons.lock_clock_rounded : Icons.event_available_rounded,
              color: booked ? const Color(0xFF2E7D32) : _accent,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(date,
                    style: GoogleFonts.inter(
                        fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
                if (from.isNotEmpty || to.isNotEmpty)
                  Text(
                    [from, to].where((e) => e.isNotEmpty).join(' – '),
                    style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                  ),
                if (bookedBy.isNotEmpty)
                  Text(bookedBy,
                      style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF94A3B8)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          farmerStatusChip(
            booked
                ? trLang(widget.lang, 'Booked', 'बुक्ड', 'बुक्ड')
                : trLang(widget.lang, 'Open', 'खाली', 'मोकळे'),
            booked ? const Color(0xFF047857) : const Color(0xFF64748B),
          ),
        ],
      ),
    );
  }
}
