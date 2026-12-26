// ==========================================================================
// FARMER PAGE (docs/02) — transport booking detail & tracking
// Web parity: /farmer/transport/:id (TransportBookingDetailView)
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../chat/chat_thread_page.dart';
import 'farmer_page_common.dart';

class TransportBookingDetailPage extends StatefulWidget {
  final String lang;
  final Map<String, dynamic> booking;
  const TransportBookingDetailPage({super.key, this.lang = 'en', required this.booking});

  @override
  State<TransportBookingDetailPage> createState() => _TransportBookingDetailPageState();
}

class _TransportBookingDetailPageState extends State<TransportBookingDetailPage> {
  static const Color _accent = Color(0xFFBE123C);

  late Map<String, dynamic> _booking;
  bool _loading = false;
  bool _openingChat = false;
  Map<String, dynamic>? _podOtp;

  static const _steps = ['booked', 'assigned', 'in_transit', 'delivered'];

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
    _refresh();
  }

  Future<void> _refresh() async {
    final id = strOf(_booking, ['id', '_id']);
    if (id.isEmpty || id.startsWith('tb_')) return;
    setState(() => _loading = true);
    final detail = await ApiService.getTransportBooking(id);
    if (mounted) {
      setState(() {
        if (detail.isNotEmpty) {
          _booking = {..._booking, ...detail};
        }
        _loading = false;
      });
    }
  }

  int get _stepIndex {
    final s = strOf(_booking, ['status'], 'booked').toLowerCase().replaceAll(' ', '_');
    if (s.contains('deliver')) return 3;
    if (s.contains('transit') || s.contains('ongoing') || s.contains('started')) return 2;
    if (s.contains('assign') || s.contains('accept') || s.contains('driver')) return 1;
    if (s.contains('cancel')) return -1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final id = strOf(_booking, ['id', '_id']);
    final status = strOf(_booking, ['status'], 'Booked');
    final stepIndex = _stepIndex;
    final cancelled = stepIndex == -1;

    return FarmerPageScaffold(
      context: context,
      onRefresh: _refresh,
      lang: widget.lang,
      title: trLang(widget.lang, 'Booking Tracking', 'बुकिंग ट्रैकिंग', 'बुकिंग ट्रॅकिंग'),
      subtitle: strOf(_booking, ['vehicleType', 'vehicle'], trLang(widget.lang, 'Vehicle Booking', 'वाहन बुकिंग', 'वाहन बुकिंग')),
      icon: Icons.local_shipping_rounded,
      iconColor: _accent,
      child: _loading
          ? const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator(color: _accent)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Status stepper
                farmerCard(
                  borderColor: const Color(0xFFFECDD3),
                  child: cancelled
                      ? Row(
                          children: [
                            const Icon(Icons.cancel_rounded, color: Color(0xFFB91C1C), size: 22),
                            const SizedBox(width: 10),
                            Text(
                              trLang(widget.lang, 'Booking Cancelled', 'बुकिंग रद्द हुई', 'बुकिंग रद्द झाली'),
                              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: const Color(0xFFB91C1C)),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < _steps.length; i++)
                              _stepRow(
                                _stepLabel(_steps[i]),
                                done: i <= stepIndex,
                                active: i == stepIndex,
                                last: i == _steps.length - 1,
                              ),
                          ],
                        ),
                ),

                // Trip details
                farmerCard(
                  borderColor: const Color(0xFFFECDD3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _detailRow(Icons.my_location_rounded, const Color(0xFF15803D),
                          trLang(widget.lang, 'Pickup', 'पिकअप', 'पिकअप'), strOf(_booking, ['pickup'], '—')),
                      const SizedBox(height: 8),
                      _detailRow(Icons.location_on_rounded, _accent,
                          trLang(widget.lang, 'Drop', 'ड्रॉप', 'ड्रॉप'), strOf(_booking, ['drop'], '—')),
                      const Divider(height: 18, color: Color(0xFFF1F5F9)),
                      _kv(trLang(widget.lang, 'Date', 'तारीख', 'तारखा'), strOf(_booking, ['date'], '—')),
                      _kv(trLang(widget.lang, 'Distance', 'दूरी', 'अंतर'), '${_booking['distanceKm'] ?? '—'} km'),
                      if (strOf(_booking, ['commodity']).isNotEmpty)
                        _kv(trLang(widget.lang, 'Commodity', 'माल', 'माल'), strOf(_booking, ['commodity'])),
                      if (_booking['weightQuintals'] != null)
                        _kv(trLang(widget.lang, 'Weight', 'वज़न', 'वजन'), '${_booking['weightQuintals']} Qtl'),
                      if (_booking['fare'] != null || _booking['totalFare'] != null)
                        _kv(trLang(widget.lang, 'Fare', 'किराया', 'भाडे'),
                            '₹${(_booking['fare'] ?? _booking['totalFare']).toString()}'),
                      _kv(trLang(widget.lang, 'Status', 'स्थिति', 'स्थिती'), status.toUpperCase()),
                    ],
                  ),
                ),

                // Chat with the transporter (room is ensured server-side at
                // acceptance) — not for local-only demo bookings.
                if (!id.startsWith('tb_') && !cancelled) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _openingChat
                          ? null
                          : () async {
                              setState(() => _openingChat = true);
                              try {
                                final room = await ApiService.openBookingChatRoom(id, persona: 'farmer');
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
                                    builder: (_) => ChatThreadPage(
                                      roomId: roomId,
                                      title: strOf(_booking, ['transporterName', 'driverName', 'transporter'],
                                          trLang(widget.lang, 'Transporter', 'ट्रांसपोर्टर', 'ट्रान्सपोर्टर')),
                                      lang: widget.lang,
                                      accent: _accent,
                                    ),
                                  ),
                                );
                              } on ApiException catch (e) {
                                if (mounted) farmerToast(context, e.message, Colors.red.shade700);
                              } finally {
                                if (mounted) setState(() => _openingChat = false);
                              }
                            },
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                      label: Text(trLang(widget.lang, 'Chat with transporter', 'ट्रांसपोर्टर से चैट', 'ट्रान्सपोर्टरशी चॅट')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _accent,
                        side: const BorderSide(color: _accent),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // POD OTP + actions (not for local-only bookings)
                if (!id.startsWith('tb_') && !cancelled && stepIndex < 3) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final otp = await ApiService.getTransportPodOtp(id);
                        setState(() => _podOtp = otp);
                      },
                      icon: const Icon(Icons.qr_code_rounded, size: 16),
                      label: Text(trLang(widget.lang, 'Show POD OTP', 'POD OTP दिखाएं', 'POD OTP दाखवा')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _accent,
                        side: const BorderSide(color: _accent),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  if (_podOtp != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: farmerCard(
                        borderColor: const Color(0xFFFECDD3),
                        child: Center(
                          child: Text(
                            strOf(_podOtp!, ['otp', 'podOtp', 'code'], '----'),
                            style: GoogleFonts.inter(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 8, color: const Color(0xFF9F1239)),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final ok = await ApiService.confirmTransportDelivery(id);
                        messenger.showSnackBar(SnackBar(
                          content: Text(
                            ok
                                ? trLang(widget.lang, 'Delivery confirmed!', 'डिलीवरी पक्की हुई!', 'डिलिव्हरी निश्चित झाली!')
                                : trLang(widget.lang, 'Could not confirm yet', 'अभी पक्का नहीं हो सका', 'आत्ता निश्चित करू शकलो नाही'),
                          ),
                          backgroundColor: ok ? const Color(0xFF15803D) : Colors.red.shade700,
                          behavior: SnackBarBehavior.floating,
                        ));
                        if (ok && mounted) {
                          setState(() => _booking['status'] = 'Delivered');
                        }
                      },
                      icon: const Icon(Icons.done_all_rounded, size: 16),
                      label: Text(trLang(widget.lang, 'Confirm Delivery', 'डिलीवरी पक्की करें', 'डिलिव्हरी निश्चित करा')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF15803D),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textStyle: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final ok = await ApiService.cancelTransportBooking(id);
                        messenger.showSnackBar(SnackBar(
                          content: Text(
                            ok
                                ? trLang(widget.lang, 'Booking cancelled', 'बुकिंग रद्द हुई', 'बुकिंग रद्द झाली')
                                : trLang(widget.lang, 'Could not cancel', 'रद्द नहीं हो सकी', 'रद्द करू शकलो नाही'),
                          ),
                          backgroundColor: const Color(0xFFB91C1C),
                          behavior: SnackBarBehavior.floating,
                        ));
                        if (ok && mounted) setState(() => _booking['status'] = 'Cancelled');
                      },
                      icon: const Icon(Icons.cancel_outlined, size: 16),
                      label: Text(trLang(widget.lang, 'Cancel Booking', 'बुकिंग रद्द करें', 'बुकिंग रद्द करा')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB91C1C),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  String _stepLabel(String step) {
    switch (step) {
      case 'booked':
        return trLang(widget.lang, 'Booked', 'बुक हुई', 'बुक झाली');
      case 'assigned':
        return trLang(widget.lang, 'Driver Assigned', 'ड्राइवर सौंपा गया', 'ड्रायव्हर नियुक्त');
      case 'in_transit':
        return trLang(widget.lang, 'In Transit', 'रास्ते में', 'मार्गावर');
      default:
        return trLang(widget.lang, 'Delivered', 'डिलीवर हुई', 'डिलिव्हर झाली');
    }
  }

  Widget _stepRow(String label, {required bool done, required bool active, required bool last}) {
    final color = done ? const Color(0xFF15803D) : const Color(0xFFCBD5E1);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(
              done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              color: color,
              size: 20,
            ),
            if (!last)
              Container(
                width: 2,
                height: 22,
                color: done ? const Color(0xFF15803D) : const Color(0xFFE2E8F0),
              ),
          ],
        ),
        const SizedBox(width: 10),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: done ? const Color(0xFF15803D) : const Color(0xFF94A3B8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _detailRow(IconData icon, Color color, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Text('$label: ', style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF94A3B8))),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF334155)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF64748B))),
          Text(v, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF334155))),
        ],
      ),
    );
  }
}
