// ==========================================================================
// LANDLORD PAGE (docs/05) — My Connections
// Web parity: /landlord/connections — leasing leads (GET /v1/land/leads
// with byStatus: new / contacted / negotiating / converted / dropped),
// status updates, notes, and the lease chat room (POST
// /v1/land/leases/{lease_id}/chat-room → generic ChatThreadPage) when the
// lead carries a lease id.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';

class LandlordConnectionsPage extends StatefulWidget {
  final String lang;
  const LandlordConnectionsPage({super.key, this.lang = 'en'});

  @override
  State<LandlordConnectionsPage> createState() => _MyConnectionsPageState();
}

class _MyConnectionsPageState extends State<LandlordConnectionsPage> {
  static const Color _accent = Color(0xFF00897B);

  static const _statuses = ['new', 'contacted', 'negotiating', 'converted', 'dropped'];

  bool _loading = true;
  List<Map<String, dynamic>> _leads = [];
  Map<String, dynamic> _byStatus = {};
  String _filter = '';
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = await ApiService.getLandLeads();
    if (!mounted) return;
    setState(() {
      _leads = d['data'] is List
          ? List<Map<String, dynamic>>.from((d['data'] as List).whereType<Map>())
          : [];
      _byStatus = d['byStatus'] is Map
          ? Map<String, dynamic>.from(d['byStatus'] as Map)
          : {};
      _loading = false;
    });
  }

  Future<void> _updateStatus(String leadId, String status) async {
    setState(() => _busyId = leadId);
    try {
      await ApiService.updateLandLeadStatus(leadId, status);
      if (mounted) {
        farmerToast(
          context,
          '${trLang(widget.lang, 'Status updated to', 'स्थिति अपडेट हुई', 'स्थिती अपडेट झाली')} "$status".',
          const Color(0xFF059669),
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showNoteDialog(Map<String, dynamic> lead) {
    final id = strOf(lead, ['id', 'leadId', '_id']);
    final noteCtrl = TextEditingController();
    bool busy = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Add Note', 'टिप्पणी जोड़ें', 'टीप जोडा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: TextField(
            controller: noteCtrl,
            minLines: 2,
            maxLines: 3,
            decoration: farmerInputDeco(trLang(widget.lang, 'Note', 'टिप्पणी', 'टीप'),
                hint: trLang(widget.lang, 'Called Ravi — will visit the plot Friday…', 'रवि को फोन किया — शुक्रवार को प्लॉट देखेंगे…', 'रवींना फोन केला — शुक्रवारी प्लॉट पाहू…')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      final note = noteCtrl.text.trim();
                      if (note.length < 2) return;
                      setDlg(() => busy = true);
                      try {
                        await ApiService.addLandLeadNote(id, note);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Note added.', 'टिप्पणी जोड़ी गई।', 'टीप जोडली.'),
                            const Color(0xFF059669),
                          );
                        }
                      } on ApiException catch (e) {
                        setDlg(() => busy = false);
                        if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(trLang(widget.lang, 'Save Note', 'टिप्पणी सहेजें', 'टीप जतन करा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openChat(Map<String, dynamic> lead) async {
    // Contact-unlock / requirement responses carry a live chat room already —
    // open it directly without requiring an active lease.
    final existingRoom = strOf(lead, ['chatRoomId', 'roomId']);
    if (existingRoom.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: existingRoom,
            title: trLang(widget.lang, 'Chat with Farmer', 'किसान से चैट', 'शेतकऱ्याशी चॅट'),
            subtitle: strOf(lead, ['farmerName', 'farmer', 'name']),
            lang: widget.lang,
            accent: _accent,
          ),
        ),
      );
      return;
    }
    final leaseId = strOf(lead, ['leaseId', 'lease_id']);
    if (leaseId.isEmpty) {
      farmerToast(
        context,
        trLang(
          widget.lang,
          'Chat unlocks once a lease is active with this farmer.',
          'लीज़ सक्रिय होने पर चैट खुलेगी।',
          'लीज सक्रिय झाल्यावर चॅट उघडेल.',
        ),
        const Color(0xFF0369A1),
      );
      return;
    }
    setState(() => _busyId = strOf(lead, ['id', 'leadId', '_id']));
    try {
      final resp = await ApiService.openLeaseChatRoom(leaseId);
      var roomId = strOf(resp, ['chatRoomId', 'roomId', 'id', '_id']);
      if (roomId.isEmpty) {
        for (final k in ['data', 'room']) {
          final nested = resp[k];
          if (nested is Map) {
            roomId = strOf(Map<String, dynamic>.from(nested), ['chatRoomId', 'roomId', 'id', '_id']);
            if (roomId.isNotEmpty) break;
          }
        }
      }
      if (roomId.isEmpty) {
        throw ApiException(trLang(
            widget.lang, 'Chat room unavailable — please try again', 'चैट रूम उपलब्ध नहीं — पुनः प्रयास करें', 'चॅट रूम उपलब्ध नाही — पुन्हा प्रयत्न करा'));
      }
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(
            roomId: roomId,
            title: trLang(widget.lang, 'Chat with Farmer', 'किसान से चैट', 'शेतकऱ्याशी चॅट'),
            subtitle: strOf(lead, ['farmerName', 'farmer', 'name']),
            lang: widget.lang,
            accent: _accent,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Color _statusColor(String s) => switch (s) {
        'new' => const Color(0xFF0369A1),
        'contacted' => _accent,
        'negotiating' => const Color(0xFFB45309),
        'converted' => const Color(0xFF059669),
        _ => const Color(0xFF64748B),
      };

  @override
  Widget build(BuildContext context) {
    final visible = _filter.isEmpty
        ? _leads
        : _leads.where((l) => strOf(l, ['status'], 'new') == _filter).toList();
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'My Connections', 'मेरे संपर्क', 'माझे संपर्क'),
      subtitle: trLang(
        widget.lang,
        'Leasing leads & farmer connections',
        'लीज़ लीड और किसान संपर्क',
        'लीज लीड्स व शेतकरी संपर्क',
      ),
      icon: Icons.people_alt_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_loading)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading connections…', 'संपर्क लोड हो रहे हैं…', 'संपर्क लोड होत आहेत…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          else ...[
            // byStatus summary chips
            farmerCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    trLang(widget.lang, 'LEADS BY STATUS', 'स्थिति अनुसार लीड', 'स्थितीनुसार लीड्स'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: const Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _statusChip(
                        trLang(widget.lang, 'All', 'सभी', 'सर्व'),
                        _leads.length,
                        _filter.isEmpty,
                        () => setState(() => _filter = ''),
                      ),
                      for (final s in _statuses)
                        _statusChip(
                          s,
                          _byStatus[s] is num ? (_byStatus[s] as num).toInt() : 0,
                          _filter == s,
                          () => setState(() => _filter = s),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (visible.isEmpty)
              farmerEmptyState(
                Icons.people_outline_rounded,
                trLang(widget.lang, 'No connections here yet', 'यहां अभी कोई संपर्क नहीं', 'येथे अजून संपर्क नाहीत'),
                trLang(
                  widget.lang,
                  'When farmers show interest in your listings, their leads appear here.',
                  'जब किसान आपकी लिस्टिंग में रुचि दिखाएंगे, उनके लीड यहां दिखेंगे।',
                  'जेव्हा शेतकरी तुमच्या लिस्टिंगमध्ये रस दाखवतील, त्यांचे लीड्स येथे दिसतील.',
                ),
                _accent,
              )
            else
              ...visible.map(_leadCard),
          ],
        ],
      ),
    );
  }

  Widget _statusChip(String label, int count, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _accent : const Color(0xFFF8FAFC),
          border: Border.all(color: active ? _accent : const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '$label ($count)',
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: active ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Widget _leadCard(Map<String, dynamic> l) {
    final id = strOf(l, ['id', 'leadId', '_id']);
    final status = strOf(l, ['status'], 'new');
    final busy = _busyId == id;
    final notes = l['notes'] is List
        ? List<Map<String, dynamic>>.from((l['notes'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final listing = l['listing'] is Map
        ? Map<String, dynamic>.from(l['listing'] as Map)
        : <String, dynamic>{};

    return farmerCard(
      borderColor: const Color(0xFFB2DFDB),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(status.toUpperCase(), _statusColor(status)),
              const Spacer(),
              if (notes.isNotEmpty)
                Text(
                  '${notes.length} ${trLang(widget.lang, 'notes', 'टिप्पणियां', 'टीपा')}',
                  style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              strOf(l, ['farmerName', 'farmer', 'name']),
              if (listing.isNotEmpty)
                '${listing['areaAcres'] ?? listing['acres'] ?? '—'} ${trLang(widget.lang, 'acres', 'एकड़', 'एकर')} · ${strOf(listing, ['village'])}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
          if (strOf(l, ['phone']).isNotEmpty)
            Text(
              '${trLang(widget.lang, 'Phone', 'फोन', 'फोन')}: ${strOf(l, ['phone'])}',
              style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
            ),
          ...notes.take(2).map((n) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '• ${strOf(n, ['note', 'text'])}',
                  style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF475569)),
                ),
              )),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in _statuses)
                if (s != status)
                  ActionChip(
                    onPressed: busy ? null : () => _updateStatus(id, s),
                    backgroundColor: const Color(0xFFF8FAFC),
                    side: BorderSide(color: _statusColor(s).withValues(alpha: 0.4)),
                    label: Text(
                      s,
                      style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.bold, color: _statusColor(s)),
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _showNoteDialog(l),
                  icon: const Icon(Icons.note_add_outlined, size: 13),
                  label: Text(trLang(widget.lang, 'Add Note', 'टिप्पणी', 'टीप')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _accent,
                    side: const BorderSide(color: Color(0xFFB2DFDB)),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => _openChat(l),
                  icon: busy
                      ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: _accent))
                      : const Icon(Icons.chat_bubble_outline_rounded, size: 13),
                  label: Text(trLang(widget.lang, 'Chat', 'चैट', 'चॅट')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0288D1),
                    side: const BorderSide(color: Color(0xFFBAE6FD)),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
