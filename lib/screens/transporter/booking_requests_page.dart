// ==========================================================================
// TRANSPORTER PAGE (docs/06, phase 2) — Booking Requests
// Web parity: /transporter/inbox — the job inbox: incoming booking requests
// with Accept / Reject (reason) / Assign driver / POD OTP / confirm
// delivery, status-filtered (Requested · Active · Delivered · Cancelled).
// Deep-links into TransporterTripDetailPage for the full trip view.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import '../farmer/farmer_page_common.dart';
import 'transporter_trip_detail_page.dart';

class TransporterBookingRequestsPage extends StatefulWidget {
  final String lang;
  const TransporterBookingRequestsPage({super.key, this.lang = 'en'});

  @override
  State<TransporterBookingRequestsPage> createState() => _TransporterBookingRequestsPageState();
}

class _TransporterBookingRequestsPageState extends State<TransporterBookingRequestsPage> {
  static const Color _accent = Color(0xFF0288D1);

  /// '' = all; otherwise one of the bucket keys below (client-side filtering).
  String _bucket = 'requested';
  bool _loading = true;
  List<Map<String, dynamic>> _bookings = [];
  String? _busyId;

  static const _buckets = ['', 'requested', 'active', 'delivered', 'closed'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final bookings = await ApiService.getTransportBookings();
    if (!mounted) return;
    setState(() {
      _bookings = bookings;
      _loading = false;
    });
  }

  bool _inBucket(Map<String, dynamic> b, String bucket) {
    final s = strOf(b, ['status']).toLowerCase();
    switch (bucket) {
      case 'requested':
        return s == 'requested' || s == 'pending' || s == 'new';
      case 'active':
        return s == 'accepted' || s == 'assigned' || s == 'in_transit' ||
            s == 'picked_up' || s == 'on_the_way';
      case 'delivered':
        return s == 'delivered';
      case 'closed':
        return s == 'cancelled' || s == 'rejected' || s == 'expired';
      default:
        return true;
    }
  }

  List<Map<String, dynamic>> get _visible =>
      _bookings.where((b) => _inBucket(b, _bucket)).toList();

  @override
  Widget build(BuildContext context) {
    final labels = [
      trLang(widget.lang, 'All', 'सभी', 'सर्व'),
      trLang(widget.lang, 'New', 'नए', 'नवीन'),
      trLang(widget.lang, 'Active', 'सक्रिय', 'सक्रिय'),
      trLang(widget.lang, 'Delivered', 'डिलीवर्ड', 'डिलिव्हर'),
      trLang(widget.lang, 'Closed', 'बंद', 'बंद'),
    ];
    final selectedIndex = _buckets.indexOf(_bucket);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(),
          farmerTabPills(
            tabs: labels,
            selected: selectedIndex < 0 ? 0 : selectedIndex,
            color: _accent,
            onTap: (i) => setState(() => _bucket = _buckets[i]),
          ),
          Expanded(
            child: RefreshIndicator(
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
                    : _visible.isEmpty
                        ? farmerEmptyState(
                            Icons.assignment_outlined,
                            trLang(widget.lang, 'No booking requests', 'कोई बुकिंग अनुरोध नहीं',
                                'कोणतीही बुकिंग विनंती नाही'),
                            trLang(
                              widget.lang,
                              'New transport requests from farmers appear here — accept them to move a load.',
                              'किसानों के नए परिवहन अनुरोध यहाँ दिखते हैं — लोड शुरू करने के लिए स्वीकारें।',
                              'शेतकऱ्यांच्या नवीन वाहतूक विनंत्या येथे दिसतात — लोड सुरू करण्यासाठी स्वीकारा.',
                            ),
                            _accent,
                          )
                        : Column(
                            children: [
                              for (final b in _visible) _buildBookingCard(b),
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
          colors: [Color(0xFF0277BD), Color(0xFF0288D1), Color(0xFF039BE5)],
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
                child: const Icon(Icons.assignment_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, 'Booking Requests', 'बुकिंग अनुरोध', 'बुकिंग विनंत्या'),
                      style: GoogleFonts.inter(
                          fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      trLang(widget.lang, 'Job inbox — accept, assign driver & confirm POD',
                          'जॉब इनबॉक्स — स्वीकारें, ड्राइवर नियुक्त करें व POD पक्का करें',
                          'जॉब इनबॉक्स — स्वीकारा, चालक नेमून द्या व POD निश्चित करा'),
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

  Widget _buildBookingCard(Map<String, dynamic> b) {
    final id = strOf(b, ['id', 'bookingId']);
    final pickup = strOf(b, ['pickup', 'pickupLocation', 'from'], '—');
    final drop = strOf(b, ['drop', 'dropLocation', 'to'], '—');
    final farmer = strOf(b, ['farmerName', 'farmer', 'customerName', 'bookedBy']);
    final phone = strOf(b, ['farmerPhone', 'customerPhone', 'contactPhone']);
    final date = strOf(b, ['date', 'pickupDate']);
    final time = strOf(b, ['pickupTime']);
    final commodity = strOf(b, ['commodity']);
    final weight = numOf(b, ['weightQuintals']);
    final fare = numOf(b, ['fareRupees', 'agreedFare', 'fare', 'quotedFare']);
    final status = strOf(b, ['status'], 'requested').toLowerCase();
    final vehicleType = strOf(b, ['vehicleType']);

    return farmerCard(
      borderColor: _accent.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$pickup ➔ $drop',
                  style: GoogleFonts.inter(
                      fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF1E293B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              farmerStatusChip(status.replaceAll('_', ' '), _statusColor(status)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (farmer.isNotEmpty) _infoChip(Icons.person_outline_rounded, farmer),
              if (phone.isNotEmpty) _infoChip(Icons.phone_outlined, phone),
              if (date.isNotEmpty)
                _infoChip(Icons.event_rounded, '$date${time.isNotEmpty ? ' · $time' : ''}'),
              if (commodity.isNotEmpty)
                _infoChip(Icons.inventory_2_outlined,
                    '$commodity${weight != null ? ' · ${weight.toStringAsFixed(weight % 1 == 0 ? 0 : 1)} q' : ''}'),
              if (vehicleType.isNotEmpty) _infoChip(Icons.local_shipping_outlined, vehicleType),
              if (fare != null) _infoChip(Icons.currency_rupee_rounded, '₹${fare.round()}'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (status == 'requested' || status == 'pending' || status == 'new') ...[
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _busyId == id
                        ? null
                        : () => _act(id, () => ApiService.acceptTransportBooking(id),
                            trLang(widget.lang, 'Booking accepted.', 'बुकिंग स्वीकारी।', 'बुकिंग स्वीकारली.')),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(trLang(widget.lang, 'Accept', 'स्वीकारें', 'स्वीकारा'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade600,
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _busyId == id ? null : () => _showRejectDialog(id),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: Text(trLang(widget.lang, 'Reject', 'अस्वीकार', 'नाकारा'),
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
              ] else
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: BorderSide(color: _accent.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TransporterTripDetailPage(bookingId: id, lang: widget.lang),
                      ),
                    ).then((_) => _load()),
                    icon: const Icon(Icons.alt_route_rounded, size: 16),
                    label: Text(
                      trLang(widget.lang, 'Open trip', 'ट्रिप खोलें', 'ट्रिप उघडा'),
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              if (farmer.isNotEmpty) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: trLang(widget.lang, 'Chat with farmer', 'किसान से चैट', 'शेतकऱ्याशी चॅट'),
                  onPressed: _busyId == id ? null : () => _openBookingChat(id, farmer),
                  icon: Icon(Icons.chat_bubble_outline_rounded, size: 18, color: _accent),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE1F5FE),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _accent),
          const SizedBox(width: 4),
          Text(text,
              style: GoogleFonts.inter(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF01579B))),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'delivered':
        return const Color(0xFF047857);
      case 'cancelled':
      case 'rejected':
        return const Color(0xFFB91C1C);
      case 'in_transit':
      case 'picked_up':
      case 'on_the_way':
      case 'assigned':
        return const Color(0xFF0288D1);
      default:
        return const Color(0xFFB45309);
    }
  }

  Future<void> _act(String id, Future<void> Function() call, String successMsg) async {
    setState(() => _busyId = id);
    try {
      await call();
      if (mounted) farmerToast(context, successMsg, _accent);
      await _load();
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showRejectDialog(String bookingId) {
    final reasonCtrl = TextEditingController();
    var busy = false;
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(trLang(widget.lang, 'Reject booking', 'बुकिंग अस्वीकार करें', 'बुकिंग नाकारा'),
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'Reason (required)', 'कारण (आवश्यक)', 'कारण (आवश्यक)'),
                  hint: trLang(widget.lang, 'Vehicle busy, rate too low…', 'वाहन व्यस्त, दर कम…', 'वाहन व्यस्त, दर कमी…'),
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
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600, foregroundColor: Colors.white),
              onPressed: busy
                  ? null
                  : () async {
                      if (reasonCtrl.text.trim().isEmpty) {
                        setDlg(() => error = trLang(
                            widget.lang, 'Enter a reason.', 'कारण दर्ज करें।', 'कारण टाका.'));
                        return;
                      }
                      setDlg(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await ApiService.rejectTransportBooking(bookingId, reasonCtrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          farmerToast(
                            context,
                            trLang(widget.lang, 'Booking rejected.', 'बुकिंग अस्वीकारित।', 'बुकिंग नाकारली.'),
                            Colors.red.shade600,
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
              child: Text(trLang(widget.lang, 'Reject', 'अस्वीकार', 'नाकारा')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openBookingChat(String bookingId, String farmerName) async {
    setState(() => _busyId = bookingId);
    try {
      final room = await ApiService.openBookingChatRoom(bookingId);
      if (!mounted) return;
      final roomId = strOf(room, ['chatRoomId', 'roomId', 'id']);
      if (roomId.isEmpty) {
        farmerToast(
          context,
          trLang(widget.lang, 'Chat is unavailable for this booking yet.',
              'इस बुकिंग के लिए चैट अभी उपलब्ध नहीं है।', 'या बुकिंगसाठी चॅट अजून उपलब्ध नाही.'),
          Colors.red.shade700,
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatThreadPage(roomId: roomId, title: farmerName),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) farmerToast(context, e.message, Colors.red.shade700);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }
}
