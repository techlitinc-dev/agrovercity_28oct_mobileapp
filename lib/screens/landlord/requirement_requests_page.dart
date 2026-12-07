// ==========================================================================
// LANDLORD PAGE (docs/05) — Requirement Requests
// Web parity: /landlord/requests — incoming lease requests (GET
// /v1/land/lease-requests) with Accept / Reject (reason) / Counter
// ({counterRentRupees, note?, durationMonths?}), and the farmer
// requirements board (GET /v1/land/requirements/browse) with Respond
// ({message, termsAccepted}).
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class RequirementRequestsPage extends StatefulWidget {
  final String lang;
  const RequirementRequestsPage({super.key, this.lang = 'en'});

  @override
  State<RequirementRequestsPage> createState() => _RequirementRequestsPageState();
}

class _RequirementRequestsPageState extends State<RequirementRequestsPage> {
  static const Color _accent = Color(0xFF00897B);

  int _tab = 0;
  bool _loading = true;
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _requirements = [];
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getIncomingLeaseRequests(),
      ApiService.getLandRequirementsBoard(),
    ]);
    if (!mounted) return;
    setState(() {
      _requests = results[0];
      _requirements = results[1];
      _loading = false;
    });
  }

  Future<void> _run(String id, Future<void> Function() action, String okMsg) async {
    setState(() => _busyId = id);
    try {
      await action();
      if (mounted) farmerToast(context, okMsg, const Color(0xFF059669));
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showCounterDialog(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'requestId', '_id']);
    final rentCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final monthsCtrl = TextEditingController();
    bool busy = false;
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Counter Offer', 'काउंटर ऑफ़र', 'काउंटर ऑफर'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: rentCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Counter rent (₹/acre/yr) *', 'काउंटर किराया (₹/एकड़/वर्ष) *', 'काउंटर भाडे (₹/एकर/वर्ष) *')),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: monthsCtrl,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(trLang(widget.lang, 'Duration (months)', 'अवधि (महीने)', 'कालावधी (महिने)')),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                minLines: 2,
                maxLines: 3,
                decoration: farmerInputDeco(trLang(widget.lang, 'Note to the farmer', 'किसान के लिए टिप्पणी', 'शेतकऱ्यासाठी टीप')),
              ),
            ],
          ),
          actions: [
            if (error != null)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8, top: 6),
                  child: Text(
                    error!,
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE11D48), fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      final rent = double.tryParse(rentCtrl.text.trim());
                      if (rent == null || rent <= 0) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter a valid counter rent.', 'सही काउंटर किराया दर्ज करें।', 'योग्य काउंटर भाडे टाका.'));
                        return;
                      }
                      setDlg(() => busy = true);
                      try {
                        await ApiService.counterLeaseRequest(
                          id,
                          counterRentRupees: rent,
                          note: noteCtrl.text.trim(),
                          durationMonths: int.tryParse(monthsCtrl.text.trim()),
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _run(id, () async {}, trLang(widget.lang, 'Counter offer sent.', 'काउंटर ऑफ़र भेजा गया।', 'काउंटर ऑफर पाठवला.'));
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(trLang(widget.lang, 'Send Counter', 'काउंटर भेजें', 'काउंटर पाठवा')),
            ),
          ],
        ),
      ),
    );
  }

  void _showRejectDialog(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'requestId', '_id']);
    final reasonCtrl = TextEditingController();
    bool busy = false;
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Reject Request', 'अनुरोध अस्वीकृत करें', 'विनंती नाकारा'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: TextField(
            controller: reasonCtrl,
            minLines: 2,
            maxLines: 3,
            decoration: farmerInputDeco(trLang(widget.lang, 'Reason (optional)', 'कारण (वैकल्पिक)', 'कारण (ऐच्छिक)')),
          ),
          actions: [
            if (error != null)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8, top: 6),
                  child: Text(
                    error!,
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE11D48), fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDlg(() => busy = true);
                      try {
                        await ApiService.rejectLeaseRequest(id, reason: reasonCtrl.text.trim());
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _run(id, () async {}, trLang(widget.lang, 'Request rejected.', 'अनुरोध अस्वीकृत।', 'विनंती नाकारली.'));
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE11D48),
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(trLang(widget.lang, 'Reject', 'अस्वीकृत', 'नाकारा')),
            ),
          ],
        ),
      ),
    );
  }

  void _showRespondDialog(Map<String, dynamic> req) {
    final id = strOf(req, ['id', 'requirementId', '_id']);
    final msgCtrl = TextEditingController();
    bool busy = false;
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            trLang(widget.lang, 'Respond to Requirement', 'आवश्यकता का उत्तर दें', 'मागणीस उत्तर द्या'),
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: TextField(
            controller: msgCtrl,
            minLines: 3,
            maxLines: 4,
            decoration: farmerInputDeco(
              trLang(widget.lang, 'Your response to the farmer…', 'किसान को आपका जवाब…', 'शेतकऱ्याला तुमचे उत्तर…'),
              hint: trLang(widget.lang, 'I have 3 acres near Dindori available from January…', 'मेरे पास दिंडोरी के पास 3 एकड़ जनवरी से उपलब्ध है…', 'माझ्याकडे दिंडोरीजवळ जानेवारीपासून ३ एकर उपलब्ध आहे…'),
            ),
          ),
          actions: [
            if (error != null)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8, top: 6),
                  child: Text(
                    error!,
                    style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFFE11D48), fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(trLang(widget.lang, 'Cancel', 'रद्द', 'रद्द करा')),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      final msg = msgCtrl.text.trim();
                      if (msg.length < 4) {
                        setDlg(() => error = trLang(widget.lang,
                            'Response must be at least 4 characters.', 'उत्तर कम से कम 4 अक्षरों का हो।', 'उत्तर किमान ४ अक्षरांचे हवे.'));
                        return;
                      }
                      setDlg(() => busy = true);
                      try {
                        await ApiService.respondLandRequirement(id, message: msg);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _run(id, () async {}, trLang(widget.lang, 'Response sent.', 'उत्तर भेजा गया।', 'उत्तर पाठवले.'));
                      } on ApiException catch (e) {
                        setDlg(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(trLang(widget.lang, 'Send Response', 'उत्तर भेजें', 'उत्तर पाठवा')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Requirement Requests', 'आवश्यकता अनुरोध', 'मागणी विनंत्या'),
      subtitle: trLang(
        widget.lang,
        'Incoming lease requests & farmer land requirements',
        'आने वाले लीज़ अनुरोध और किसानों की भूमि आवश्यकताएं',
        'येणाऱ्या लीज विनंत्या व शेतकऱ्यांच्या जमीन मागण्या',
      ),
      icon: Icons.inbox_rounded,
      iconColor: _accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          farmerTabPills(
            tabs: [
              '${trLang(widget.lang, 'Lease Requests', 'लीज़ अनुरोध', 'लीज विनंत्या')} (${_requests.length})',
              '${trLang(widget.lang, 'Farmer Requirements', 'किसान आवश्यकताएं', 'शेतकरी मागण्या')} (${_requirements.length})',
            ],
            selected: _tab,
            color: _accent,
            onTap: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 10),
          if (_loading)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          else if (_tab == 0) ...[
            if (_requests.isEmpty)
              farmerEmptyState(
                Icons.inbox_outlined,
                trLang(widget.lang, 'No lease requests yet', 'अभी कोई लीज़ अनुरोध नहीं', 'अजून लीज विनंत्या नाहीत'),
                trLang(
                  widget.lang,
                  'When a farmer sends interest on your listing, the request appears here.',
                  'जब कोई किसान आपकी लिस्टिंग पर रुचि भेजेगा, अनुरोध यहां दिखेगा।',
                  'जेव्हा शेतकरी तुमच्या लिस्टिंगवर रस दाखवेल, विनंती येथे दिसेल.',
                ),
                _accent,
              )
            else
              ..._requests.map(_requestCard),
          ] else ...[
            if (_requirements.isEmpty)
              farmerEmptyState(
                Icons.search_off_rounded,
                trLang(widget.lang, 'No farmer requirements right now', 'अभी कोई किसान आवश्यकता नहीं', 'सध्या शेतकरी मागण्या नाहीत'),
                trLang(
                  widget.lang,
                  'Farmers looking for land post requirements here — respond to lease your plot.',
                  'ज़मीन ढूंढ रहे किसान यहां आवश्यकता पोस्ट करते हैं — अपनी ज़मीन लीज़ पर देने हेतु उत्तर दें।',
                  'जमीन शोधणारे शेतकरी येथे मागण्या पोस्ट करतात — तुमची जमीन लीजवर देण्यासाठी उत्तर द्या.',
                ),
                _accent,
              )
            else
              ..._requirements.map(_requirementCard),
          ],
        ],
      ),
    );
  }

  Widget _requestCard(Map<String, dynamic> r) {
    final id = strOf(r, ['id', 'requestId', '_id']);
    final status = strOf(r, ['status'], 'pending');
    final busy = _busyId == id;
    final offered = r['offeredRentRupees'];
    return farmerCard(
      borderColor: const Color(0xFFB2DFDB),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(status.toUpperCase(), status == 'accepted' ? const Color(0xFF059669) : _accent),
              const Spacer(),
              Text(
                '#$id',
                style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              strOf(r, ['farmerName', 'farmer', 'requesterName']),
              if (strOf(r, ['intendedCrop']).isNotEmpty)
                '${trLang(widget.lang, 'crop', 'फसल', 'पीक')}: ${strOf(r, ['intendedCrop'])}',
              if (r['durationMonths'] is num)
                '${r['durationMonths']} ${trLang(widget.lang, 'months', 'महीने', 'महिने')}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
          if (strOf(r, ['message']).isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              '“${strOf(r, ['message'])}”',
              style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF475569), height: 1.35),
            ),
          ],
          if (offered is num) ...[
            const SizedBox(height: 3),
            Text(
              '${trLang(widget.lang, 'Offered rent', 'प्रस्तावित किराया', 'प्रस्तावित भाडे')}: ₹${offered.round()} ${trLang(widget.lang, 'per acre/year', 'प्रति एकड़/वर्ष', 'प्रति एकर/वर्ष')}',
              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w700, color: const Color(0xFF047857)),
            ),
          ],
          if (status == 'pending' || status == 'countered') ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: busy
                        ? null
                        : () => _run(
                              id,
                              () => ApiService.acceptLeaseRequest(id),
                              trLang(widget.lang, 'Request accepted.', 'अनुरोध स्वीकृत।', 'विनंती मान्य.'),
                            ),
                    icon: const Icon(Icons.check_rounded, size: 14),
                    label: Text(trLang(widget.lang, 'Accept', 'स्वीकारें', 'मान्य')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () => _showCounterDialog(r),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 13),
                    label: Text(trLang(widget.lang, 'Counter', 'काउंटर', 'काउंटर')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: const BorderSide(color: Color(0xFFB2DFDB)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () => _showRejectDialog(r),
                    icon: const Icon(Icons.close_rounded, size: 13),
                    label: Text(trLang(widget.lang, 'Reject', 'अस्वीकृत', 'नाकारा')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE11D48),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _requirementCard(Map<String, dynamic> r) {
    final acres = r['areaAcres'] ?? r['acres'];
    return farmerCard(
      borderColor: const Color(0xFFB2DFDB),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              farmerStatusChip(
                trLang(widget.lang, 'REQUIREMENT', 'आवश्यकता', 'मागणी'),
                const Color(0xFF64748B),
              ),
              const Spacer(),
              Text(
                '#${strOf(r, ['id', 'requirementId', '_id'])}',
                style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (acres is num) '$acres ${trLang(widget.lang, 'acres wanted', 'एकड़ चाहिए', 'एकर हवे')}',
              strOf(r, ['village', 'district']),
              if (r['budgetRupees'] is num) '₹${(r['budgetRupees'] as num).round()} ${trLang(widget.lang, 'budget', 'बजट', 'बजेट')}',
            ].where((e) => e.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
          ),
          if (strOf(r, ['notes', 'message', 'description']).isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              '“${strOf(r, ['notes', 'message', 'description'])}”',
              style: GoogleFonts.inter(fontSize: 10.5, fontStyle: FontStyle.italic, color: const Color(0xFF475569), height: 1.35),
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _busyId == strOf(r, ['id', 'requirementId', '_id'])
                  ? null
                  : () => _showRespondDialog(r),
              icon: const Icon(Icons.reply_rounded, size: 14),
              label: Text(trLang(widget.lang, 'Respond', 'उत्तर दें', 'उत्तर द्या')),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 9),
                textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
