// ==========================================================================
// MILK VENDOR — ADD / EDIT CLIENT SHEET (website ClientsTab form parity)
// "Add Client with all options": Name*, WhatsApp/mobile (with country
// code)*, Alternate phone, Delivery address/area, Default product*,
// Default quantity (litres)*, Rate ₹/L* (create only), Delivery schedule*
// (Daily / Alternate days / Specific weekdays / Weekly / Monthly /
// One-time — with conditional Weekdays chips / One-time date), Start date*,
// Default shift, Billing cycle override (Use vendor default / Weekly /
// Fifteen days / Monthly / Custom), Opening balance (₹), Delivery notes.
// Payload matches the website addClient/updateClient bodies →
// POST|PATCH /v1/milk-vendor/clients (free-form body, swagger-verified).
// 2026-12-19: the server REQUIRES defaultProductId from the vendor's own
// product list (live-probed 422 INVALID_PRODUCT) — fresh vendors with no
// products now create their first product inline (the Rate ₹/L field
// becomes its default rate). WhatsApp numbers are E.164-normalized.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class MilkClientFormSheet {
  /// Returns true when a client was created/updated.
  static Future<bool> show(
    BuildContext context, {
    String lang = 'en',
    Map<String, dynamic>? existing,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ClientFormSheet(lang: lang, existing: existing),
    );
    return saved ?? false;
  }
}

class _ClientFormSheet extends StatefulWidget {
  final String lang;
  final Map<String, dynamic>? existing;
  const _ClientFormSheet({required this.lang, this.existing});

  @override
  State<_ClientFormSheet> createState() => _ClientFormSheetState();
}

class _ClientFormSheetState extends State<_ClientFormSheet> {
  static const Color _accent = Color(0xFFC68A00);
  static const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final _name = TextEditingController();
  final _whatsapp = TextEditingController();
  final _altPhone = TextEditingController();
  final _address = TextEditingController();
  final _qty = TextEditingController();
  final _rate = TextEditingController();
  final _startDate = TextEditingController();
  final _oneTimeDate = TextEditingController();
  final _openingBalance = TextEditingController();
  final _notes = TextEditingController();
  String? _productId;
  String _productFallback = 'Cow';
  final _newProductName = TextEditingController();
  String _newProductType = 'Cow';
  String _scheduleType = 'daily';
  final Set<int> _weekdays = {};
  String _shift = 'morning';
  String _billingCycle = '';
  List<Map<String, dynamic>> _products = [];
  bool _loadingProducts = true;
  bool _saving = false;
  String? _error;

  bool get isEdit => widget.existing != null;
  bool get _needsProduct =>
      !isEdit && !_loadingProducts && _products.isEmpty;

  @override
  void initState() {
    super.initState();
    final e = widget.existing ?? {};
    _name.text = strOf(e, ['name']);
    _whatsapp.text = strOf(e, ['whatsappNumber', 'phone']);
    _altPhone.text = strOf(e, ['alternatePhone']);
    _address.text = strOf(e, ['address']);
    _qty.text = _litres(e).toString();
    final rateRupees = strOf(e, ['rateRupees']);
    _rate.text = rateRupees.isNotEmpty
        ? rateRupees
        : ((numOf(e, ['ratePaisaPerUnit']) ?? 0) > 0
            ? ((numOf(e, ['ratePaisaPerUnit'])!) / 100).toString()
            : '');
    _startDate.text = strOf(e, ['scheduleStartDate', 'startDate']);
    _oneTimeDate.text = strOf(e, ['oneTimeDate']);
    _openingBalance.text = (numOf(e, ['openingBalancePaisa']) ?? 0) > 0
        ? ((numOf(e, ['openingBalancePaisa'])!) / 100).toString()
        : '';
    _notes.text = strOf(e, ['deliveryNotes']);
    final pid = strOf(e, ['defaultProductId']);
    _productId = pid.isEmpty ? null : pid;
    _productFallback = strOf(e, ['milkType'], 'Cow');
    final st = strOf(e, ['scheduleType'], 'daily');
    _scheduleType = ['daily', 'alternateDays', 'specificWeekdays', 'weekly', 'monthly', 'oneTime']
            .contains(st)
        ? st
        : 'daily';
    if (e['weekdays'] is List) {
      _weekdays.addAll((e['weekdays'] as List).whereType<num>().map((v) => v.toInt()));
    }
    final sh = strOf(e, ['defaultShift'], 'morning');
    _shift = sh == 'evening' ? 'evening' : 'morning';
    final cyc = strOf(e, ['billingCycle']);
    _billingCycle = ['weekly', 'fifteenDays', 'monthly', 'custom'].contains(cyc) ? cyc : '';
    _loadProducts();
  }

  double _litres(Map<String, dynamic> e) {
    final ml = numOf(e, ['defaultQuantityMilliLitres']);
    if (ml != null) return ml / 1000;
    return numOf(e, ['defaultLiters', 'defaultQuantityLiters'])?.toDouble() ?? 0;
  }

  Future<void> _loadProducts() async {
    final products = await ApiService.getMilkProducts();
    if (!mounted) return;
    setState(() {
      _products = products;
      _loadingProducts = false;
      if (_productId == null && _products.isNotEmpty) {
        _productId = strOf(_products.first, ['id', 'productId']);
      }
    });
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => ctrl.text = picked.toIso8601String().substring(0, 10));
    }
  }

  bool get _canSubmit =>
      !_saving &&
      _name.text.trim().isNotEmpty &&
      _whatsapp.text.trim().isNotEmpty &&
      (num.tryParse(_qty.text.trim()) ?? 0) > 0 &&
      _startDate.text.trim().isNotEmpty &&
      (_scheduleType != 'specificWeekdays' || _weekdays.isNotEmpty) &&
      (_scheduleType != 'oneTime' || _oneTimeDate.text.trim().isNotEmpty) &&
      (isEdit || (num.tryParse(_rate.text.trim()) ?? 0) > 0) &&
      (!_needsProduct || _newProductName.text.trim().isNotEmpty) &&
      (_products.isEmpty || _productId != null);

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final rateRupees = num.tryParse(_rate.text.trim()) ?? 0;
      // 2026-12-19: the server rejects clients without a defaultProductId
      // from the vendor's own product list (live-probed 422 INVALID_PRODUCT
      // when the vendor has no products and the app sent a milkType
      // fallback). Fresh vendors therefore create their first product here.
      String? productId = _productId;
      if (_needsProduct) {
        productId = await ApiService.createMilkProduct(
            _newProductName.text.trim(), rateRupees.toDouble());
      }
      final payload = <String, dynamic>{
        'name': _name.text.trim(),
        'whatsappNumber': _e164(_whatsapp.text.trim()),
        'address': _address.text.trim(),
        'deliveryNotes': _notes.text.trim(),
        'defaultQuantityMilliLitres': ((num.tryParse(_qty.text.trim()) ?? 0) * 1000).round(),
        'scheduleType': _scheduleType,
        'scheduleStartDate': _startDate.text.trim(),
        'defaultShift': _shift,
        'openingBalancePaisa': ((num.tryParse(_openingBalance.text.trim()) ?? 0) * 100).round(),
      };
      if (_altPhone.text.trim().isNotEmpty) payload['alternatePhone'] = _altPhone.text.trim();
      if (productId != null) {
        payload['defaultProductId'] = productId;
      } else {
        payload['milkType'] = _productFallback;
      }
      if (_scheduleType == 'specificWeekdays') {
        payload['weekdays'] = _weekdays.toList()..sort();
      }
      if (_scheduleType == 'oneTime') payload['oneTimeDate'] = _oneTimeDate.text.trim();
      if (_billingCycle.isNotEmpty) payload['billingCycle'] = _billingCycle;

      if (!isEdit) {
        payload['ratePaisaPerUnit'] = (rateRupees * 100).round();
        await ApiService.saveMilkClient(payload);
      } else {
        if (rateRupees > 0) {
          payload['ratePaisaPerUnit'] = (rateRupees * 100).round();
          payload['effectiveFrom'] = DateTime.now().toIso8601String().substring(0, 10);
        }
        await ApiService.saveMilkClient(payload,
            clientId: strOf(widget.existing!, ['id', 'clientId']));
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  /// 10-digit local mobiles are normalized to E.164 (+91…) before sending.
  String _e164(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    return phone;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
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
                trLang(widget.lang,
                    isEdit ? 'Edit Delivery Client' : 'Add Delivery Client',
                    isEdit ? 'डिलीवरी ग्राहक संपादित' : 'डिलीवरी ग्राहक जोड़ें',
                    isEdit ? 'डिलिव्हरी ग्राहक सुधारा' : 'डिलिव्हरी ग्राहक जोडा'),
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                onChanged: (_) => setState(() {}),
                decoration: farmerInputDeco(trLang(widget.lang, 'Name *', 'नाम *', 'नाव *'),
                    icon: Icons.person_outline_rounded),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _whatsapp,
                onChanged: (_) => setState(() {}),
                keyboardType: TextInputType.phone,
                decoration: farmerInputDeco(
                  trLang(widget.lang, 'WhatsApp / mobile (with country code) *', 'व्हाट्सऐप / मोबाइल (देश कोड सहित) *', 'व्हॉट्सअ‍ॅप / मोबाइल (देश कोडसह) *'),
                  hint: '+919812345678',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _altPhone,
                keyboardType: TextInputType.phone,
                decoration: farmerInputDeco(trLang(widget.lang, 'Alternate phone', 'वैकल्पिक फ़ोन', 'पर्यायी फोन')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _address,
                decoration: farmerInputDeco(
                    trLang(widget.lang, 'Delivery address / area', 'डिलीवरी पता / क्षेत्र', 'डिलिव्हरी पत्ता / भाग')),
              ),
              const SizedBox(height: 10),
              if (_loadingProducts)
                const LinearProgressIndicator(minHeight: 2, color: _accent)
              else if (_products.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _productId,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Default product *', 'डिफ़ॉल्ट उत्पाद *', 'डिफॉल्ट उत्पाद *')),
                  items: [
                    for (final p in _products)
                      DropdownMenuItem(
                        value: strOf(p, ['id', 'productId']),
                        child: Text(strOf(p, ['name'], '—'), style: GoogleFonts.inter(fontSize: 12)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _productId = v),
                )
              else if (_needsProduct) ...[
                // 2026-12-19: the server requires defaultProductId from the
                // vendor's own product list — a fresh vendor creates the
                // first product right here (the Rate ₹/L field doubles as
                // the product's default rate).
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _accent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, size: 15, color: _accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          trLang(widget.lang,
                              'No milk products yet — your first product is created with this client (the Rate ₹/L above becomes its default rate).',
                              'अभी कोई दूध उत्पाद नहीं — यह ग्राहक जुड़ते ही आपका पहला उत्पाद बन जाएगा (ऊपर का भाव ₹/ली इसकी डिफ़ॉल्ट दर होगा)।',
                              'अजून कोणतेही दूध उत्पाद नाही — हा ग्राहक जोडताच तुमचे पहिले उत्पाद तयार होईल (वरील भाव ₹/लि हेच त्याचे डिफॉल्ट दर).'),
                          style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF7C5800)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _newProductName,
                  onChanged: (_) => setState(() {}),
                  decoration: farmerInputDeco(
                      trLang(widget.lang, 'Product name *', 'उत्पाद का नाम *', 'उत्पादाचे नाव *'),
                      hint: 'Cow Milk',
                      icon: Icons.water_drop_outlined),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _newProductType,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Milk type', 'दूध का प्रकार', 'दुधाचा प्रकार')),
                  items: ['Cow', 'Buffalo', 'Mixed']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => setState(() => _newProductType = v ?? _newProductType),
                ),
              ] else
                DropdownButtonFormField<String>(
                  initialValue: _productFallback,
                  decoration: farmerInputDeco(trLang(widget.lang, 'Default product *', 'डिफ़ॉल्ट उत्पाद *', 'डिफॉल्ट उत्पाद *')),
                  items: ['Cow', 'Buffalo', 'Mixed']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t, style: GoogleFonts.inter(fontSize: 12))))
                      .toList(),
                  onChanged: (v) => setState(() => _productFallback = v ?? _productFallback),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _qty,
                      onChanged: (_) => setState(() {}),
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, 'Default quantity (litres) *', 'डिफ़ॉल्ट मात्रा (लीटर) *', 'डिफॉल्ट प्रमाण (लिटर) *'),
                        icon: Icons.water_drop_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _rate,
                      onChanged: (_) => setState(() {}),
                      keyboardType: TextInputType.number,
                      decoration: farmerInputDeco(
                        trLang(widget.lang, isEdit ? 'Rate ₹/L (blank = keep)' : 'Rate ₹/L *', 'भाव ₹/ली (खाली = वही)', 'भाव ₹/लि (रिकामे = तेच)'),
                        icon: Icons.currency_rupee_rounded,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _scheduleType,
                decoration: farmerInputDeco(trLang(widget.lang, 'Delivery schedule *', 'डिलीवरी शेड्यूल *', 'डिलिव्हरी वेळापत्रक *')),
                items: [
                  DropdownMenuItem(value: 'daily', child: Text(trLang(widget.lang, 'Daily', 'रोज़', 'रोज'), style: GoogleFonts.inter(fontSize: 12))),
                  DropdownMenuItem(value: 'alternateDays', child: Text(trLang(widget.lang, 'Alternate days', 'एक-एक दिन', 'एक दिवसाआड'), style: GoogleFonts.inter(fontSize: 12))),
                  DropdownMenuItem(value: 'specificWeekdays', child: Text(trLang(widget.lang, 'Specific weekdays', 'चुनिंदा दिन', 'निवडक वार'), style: GoogleFonts.inter(fontSize: 12))),
                  DropdownMenuItem(value: 'weekly', child: Text(trLang(widget.lang, 'Weekly', 'साप्ताहिक', 'साप्ताहिक'), style: GoogleFonts.inter(fontSize: 12))),
                  DropdownMenuItem(value: 'monthly', child: Text(trLang(widget.lang, 'Monthly', 'मासिक', 'मासिक'), style: GoogleFonts.inter(fontSize: 12))),
                  DropdownMenuItem(value: 'oneTime', child: Text(trLang(widget.lang, 'One-time', 'एक बार', 'एकदाच'), style: GoogleFonts.inter(fontSize: 12))),
                ],
                onChanged: (v) => setState(() => _scheduleType = v ?? _scheduleType),
              ),
              if (_scheduleType == 'specificWeekdays') ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: [
                    for (var i = 0; i < 7; i++)
                      FilterChip(
                        label: Text(_weekdayNames[i], style: GoogleFonts.inter(fontSize: 11)),
                        selected: _weekdays.contains(i),
                        selectedColor: _accent,
                        labelStyle: GoogleFonts.inter(
                          fontSize: 11,
                          color: _weekdays.contains(i) ? Colors.white : const Color(0xFF334155),
                        ),
                        onSelected: (sel) => setState(() {
                          if (sel) {
                            _weekdays.add(i);
                          } else {
                            _weekdays.remove(i);
                          }
                        }),
                      ),
                  ],
                ),
              ],
              if (_scheduleType == 'oneTime') ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => _pickDate(_oneTimeDate),
                  borderRadius: BorderRadius.circular(10),
                  child: InputDecorator(
                    decoration: farmerInputDeco(trLang(widget.lang, 'One-time date *', 'एक-बार तारीख *', 'एकदाच तारीख *')),
                    child: Text(
                      _oneTimeDate.text,
                      style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: _oneTimeDate.text.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF1E293B)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              InkWell(
                onTap: () => _pickDate(_startDate),
                borderRadius: BorderRadius.circular(10),
                child: InputDecorator(
                  decoration: farmerInputDeco(trLang(widget.lang, 'Start date *', 'शुरुआती तारीख *', 'सुरुवातीची तारीख *')),
                  child: Text(
                    _startDate.text,
                    style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: _startDate.text.isEmpty ? const Color(0xFF94A3B8) : const Color(0xFF1E293B)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _shift,
                      decoration: farmerInputDeco(trLang(widget.lang, 'Shift', 'शिफ्ट', 'शिफ्ट')),
                      items: [
                        DropdownMenuItem(value: 'morning', child: Text(trLang(widget.lang, 'Morning', 'सुबह', 'सकाळ'), style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'evening', child: Text(trLang(widget.lang, 'Evening', 'शाम', 'संध्याकाळ'), style: GoogleFonts.inter(fontSize: 12))),
                      ],
                      onChanged: (v) => setState(() => _shift = v ?? _shift),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _billingCycle,
                      decoration: farmerInputDeco(trLang(widget.lang, 'Billing cycle override', 'बिलिंग चक्र ओवरराइड', 'बिलिंग चक्र ओव्हरराइड')),
                      items: [
                        DropdownMenuItem(value: '', child: Text(trLang(widget.lang, 'Use vendor default', 'विक्रेता डिफ़ॉल्ट', 'विक्रेता डिफॉल्ट'), style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'weekly', child: Text(trLang(widget.lang, 'Weekly', 'साप्ताहिक', 'साप्ताहिक'), style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'fifteenDays', child: Text(trLang(widget.lang, 'Fifteen days', 'पंद्रह दिन', 'पंधरा दिवस'), style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'monthly', child: Text(trLang(widget.lang, 'Monthly', 'मासिक', 'मासिक'), style: GoogleFonts.inter(fontSize: 12))),
                        DropdownMenuItem(value: 'custom', child: Text(trLang(widget.lang, 'Custom', 'कस्टम', 'कस्टम'), style: GoogleFonts.inter(fontSize: 12))),
                      ],
                      onChanged: (v) => setState(() => _billingCycle = v ?? ''),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _openingBalance,
                keyboardType: TextInputType.number,
                decoration: farmerInputDeco(
                    trLang(widget.lang, 'Opening balance (₹)', 'प्रारंभिक शेष (₹)', 'सुरुवातीची शिल्लक (₹)')),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notes,
                maxLines: 2,
                decoration: farmerInputDeco(trLang(widget.lang, 'Delivery notes', 'डिलीवरी नोट्स', 'डिलिव्हरी नोट्स')),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: GoogleFonts.inter(fontSize: 11.5, color: Colors.red.shade700)),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _canSubmit ? _save : null,
                icon: _saving
                    ? const SizedBox(
                        width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.person_add_alt_rounded, size: 18),
                label: Text(
                  trLang(widget.lang, isEdit ? 'Save Changes' : 'Add Client',
                      isEdit ? 'परिवर्तन सहेजें' : 'ग्राहक जोड़ें', isEdit ? 'बदल जतन करा' : 'ग्राहक जोडा'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
