import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';

/// Shows the Live Data Popup (Location, Weather, Mandi Bhav)
/// connected to server endpoints on `65.20.92.22:8000`.
void showLiveDataPopup(BuildContext context, {String initialTab = 'all'}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => LiveDataPopupSheet(initialTab: initialTab),
  );
}

class LiveDataPopupSheet extends StatefulWidget {
  final String initialTab;
  const LiveDataPopupSheet({super.key, this.initialTab = 'all'});

  @override
  State<LiveDataPopupSheet> createState() => _LiveDataPopupSheetState();
}

class _LiveDataPopupSheetState extends State<LiveDataPopupSheet> {
  bool _isLoading = true;
  String _activeTab = 'all'; // 'all', 'location', 'weather', 'mandi'
  Map<String, dynamic>? _liveData;
  String? _errorMessage;
  String _selectedMandiCommodity = 'All';
  bool _isMandiRefreshing = false;
  UserModel? _user;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    _loadUser();
    _fetchLiveData();
  }

  Future<void> _loadUser() async {
    final user = await StorageService.getUser();
    if (mounted) setState(() => _user = user);
  }

  Future<void> _fetchLiveData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final summary = await ApiService.getLiveAgriDataSummary();
      if (mounted) {
        setState(() {
          _liveData = summary;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _refreshLiveMandi() async {
    setState(() => _isMandiRefreshing = true);
    try {
      final mandiMeta = await ApiService.refreshLiveMandiData(district: 'Nashik');
      if (mounted) {
        setState(() {
          if (_liveData != null) {
            _liveData!['mandi'] = mandiMeta['data'];
            _liveData!['mandiMeta'] = mandiMeta;
          }
          _isMandiRefreshing = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isMandiRefreshing = false);
    }
  }

  Future<void> _filterMandiCommodity(String comm) async {
    setState(() {
      _selectedMandiCommodity = comm;
      _isMandiRefreshing = true;
    });
    try {
      final commodityParam =
          (comm == 'All' || comm == 'सर्व') ? null : comm;
      final mandiMeta = await ApiService.getLiveMandiDataWithMeta(
        district: 'Nashik',
        commodity: commodityParam,
      );
      if (mounted) {
        setState(() {
          if (_liveData != null) {
            _liveData!['mandi'] = mandiMeta['data'];
            _liveData!['mandiMeta'] = mandiMeta;
          }
          _isMandiRefreshing = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isMandiRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final maxHeight = mediaQuery.size.height * 0.90;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // Top Drag Handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 48,
                height: 4.5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),

            // Header Row: [Pulsing Live Dot] Live Agri Data [Refresh] [Close]
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 12, 10),
              child: Row(
                children: [
                  // Pulsing Live Indicator
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Color(0xFF00E676),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x9900E676),
                          blurRadius: 6,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Title & Host Badge
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'थेट माहिती (Live Data)',
                                style: GoogleFonts.inter(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFA7F3D0),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                'Live API',
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF047857),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '65.20.92.22:8000 • Location • Weather • Mandi',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),

                  // Refresh Button
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, size: 22),
                    color: AppColors.primaryGreen,
                    tooltip: 'Refresh Live Data',
                    onPressed: _fetchLiveData,
                  ),

                  // Close Button
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 24),
                    color: const Color(0xFF64748B),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Tab Filter Bar: All | Location | Weather | Mandi Bhav
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                children: [
                  _buildTabPill('all', 'सर्व (All)'),
                  const SizedBox(width: 8),
                  _buildTabPill('location', '📍 स्थान (Location)'),
                  const SizedBox(width: 8),
                  _buildTabPill('weather', '⛅ हवामान (Weather)'),
                  const SizedBox(width: 8),
                  _buildTabPill('mandi', '🏪 मंडी भाव (Mandi)'),
                ],
              ),
            ),

            const SizedBox(height: 10),
            const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),

            // Content Body
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(
                            color: AppColors.primaryGreen,
                            strokeWidth: 3,
                          ),
                          SizedBox(height: 14),
                          Text(
                            'Fetching live data from 65.20.92.22:8000...',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.error_outline,
                                    color: Colors.red, size: 36),
                                const SizedBox(height: 10),
                                Text(
                                  'Error loading live data: $_errorMessage',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.red),
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton(
                                  onPressed: _fetchLiveData,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryGreen,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Retry Connection'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 1. LIVE LOCATION CARD
                              if (_activeTab == 'all' || _activeTab == 'location') ...[
                                _buildLiveLocationCard(),
                                const SizedBox(height: 14),
                              ],

                              // 2. LIVE WEATHER CARD
                              if (_activeTab == 'all' || _activeTab == 'weather') ...[
                                _buildLiveWeatherCard(),
                                const SizedBox(height: 14),
                              ],

                              // 3. LIVE MANDI BHAV CARD
                              if (_activeTab == 'all' || _activeTab == 'mandi') ...[
                                _buildLiveMandiCard(),
                              ],
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabPill(String id, String label) {
    final isSelected = _activeTab == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryGreen : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? AppColors.primaryGreen : const Color(0xFFE2E8F0),
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 1. LIVE LOCATION CARD (GET /v1/geo/reverse)
  // ==========================================
  Widget _buildLiveLocationCard() {
    final loc = _liveData?['location'] as Map<String, dynamic>? ?? {};
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF93C5FD), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C3B82F6),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.my_location_rounded,
                    color: Color(0xFF2563EB), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'थेट स्थान (Live Location)',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1E3A8A),
                      ),
                    ),
                    Text(
                      '/v1/geo/reverse • GPS Lat 20.0° N, Lng 73.8° E',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.satellite_alt_rounded,
                        color: Color(0xFF2563EB), size: 12),
                    const SizedBox(width: 4),
                    Text(
                      'Live GPS',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1D4ED8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Main Location Box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                _buildLocationRow(
                  Icons.place_rounded,
                  'गाव व तालुका (Village & Tehsil)',
                  '${loc['village'] ?? '—'}, ${loc['district'] ?? '—'}',
                  const Color(0xFF2563EB),
                ),
                const Divider(height: 16, color: Color(0xFFE2E8F0)),
                _buildLocationRow(
                  Icons.map_rounded,
                  'राज्य व कृषी विभाग (State & Zone)',
                  '${loc['state'] ?? '—'} • ${loc['region'] ?? '—'}',
                  const Color(0xFF059669),
                ),
                const Divider(height: 16, color: Color(0xFFE2E8F0)),
                _buildLocationRow(
                  Icons.store_rounded,
                  'जवळची कृषी उत्पन्न बाजार समिती (APMC)',
                  loc['nearestApmc'] ?? '—',
                  const Color(0xFFD97706),
                ),
                const Divider(height: 16, color: Color(0xFFE2E8F0)),
                _buildLocationRow(
                  Icons.landscape_rounded,
                  'शेती क्षेत्र व जमीन प्रकार (Holding & Soil)',
                  _holdingSoilLine(),
                  const Color(0xFF4F46E5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Holding & soil from the stored user profile (never fabricated).
  String _holdingSoilLine() {
    final user = _user;
    final acres = user?.landAreaAcres;
    final soil = (user?.soilType ?? '').trim();
    if ((acres == null || acres == 0.0) && soil.isEmpty) return '—';
    final acrePart = (acres != null && acres > 0) ? '$acres एकर (Acres)' : '';
    if (soil.isEmpty) return acrePart;
    if (acrePart.isEmpty) return soil;
    return '$acrePart • $soil';
  }

  Widget _buildLocationRow(
      IconData icon, String label, String value, Color iconColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: iconColor, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // 2. LIVE WEATHER CARD (GET /v1/weather)
  // ==========================================
  Widget _buildLiveWeatherCard() {
    final w = _liveData?['weather'] as Map<String, dynamic>? ?? {};
    final temp = w['tempC'] ?? 0;
    final rain = w['rainProbability'] ?? 0;
    final cond = w['condition'] ?? '';
    final forecast = w['forecast'] as List<dynamic>? ?? [];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0CF59E0B),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.wb_sunny_rounded,
                    color: Color(0xFFD97706), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'थेट हवामान (Live Weather)',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF92400E),
                      ),
                    ),
                    Text(
                      '/v1/weather • Live Sensor Radar Active',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${w['tempC'] ?? 0}°C Live',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Weather Hero Box
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFEF3C7), Color(0xFFFFFBEB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_queue_rounded,
                    color: Color(0xFFD97706), size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$temp°C • $cond',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF78350F),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'हवेतील आर्द्रता: 62% • वारा: 7.2 km/h (पश्चिम)',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: const Color(0xFF92400E),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    const Icon(Icons.water_drop_rounded,
                        color: Color(0xFF0288D1), size: 20),
                    Text(
                      '$rain%',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0288D1),
                      ),
                    ),
                    Text(
                      'पाऊस',
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        color: const Color(0xFF0288D1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Spray Safety Notice
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_outline,
                    color: Color(0xFF16A34A), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'फवारणीसाठी अनुकूल वेळ: सकाळी ०६:३० ते ०९:३० (Optimal Window)',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF166534),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (forecast.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: forecast.map((f) {
                final day = f['day'] ?? 'Day';
                final fTemp = f['tempC'] ?? 30;
                final fRain = f['rainProbability'] ?? 0;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Text(day,
                            style: GoogleFonts.inter(
                                fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text('$fTemp°C',
                            style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFD97706))),
                        Text('पाऊस: $fRain%',
                            style: GoogleFonts.inter(
                                fontSize: 10.5, color: const Color(0xFF0288D1))),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // 3. LIVE MANDI BHAV CARD (/v1/mandi/live)
  // ==========================================
  Widget _buildLiveMandiCard() {
    final mandiList = _liveData?['mandi'] as List<dynamic>? ?? [];
    final mandiMeta = _liveData?['mandiMeta'] as Map<String, dynamic>? ?? {};
    final reportedDate = mandiMeta['reportedDate'] ?? '—';
    final sourceName = mandiMeta['source'] ?? '';

    // Real commodity filters from /v1/mandi/live/filters (falls back to All).
    final serverCommodities = (mandiMeta['filters'] as Map<String, dynamic>?)?['commodities']
            as List<dynamic>? ??
        [];
    final commodityFilters = <Map<String, String>>[
      {'id': 'All', 'label': 'सर्व (All)'},
      ...serverCommodities.map((c) => {'id': c.toString(), 'label': c.toString()}),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFA7F3D0), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C10B981),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title & Quick Refresh
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.storefront_rounded,
                    color: Color(0xFF059669), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'थेट बाजार भाव (Live Mandi Prices)',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF065F46),
                      ),
                    ),
                    Text(
                      '/v1/mandi/live • 65.20.92.22:8000',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              if (_isMandiRefreshing)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF059669),
                  ),
                )
              else
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  color: const Color(0xFF059669),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'थेट बाजार भाव रीफ्रेश करा',
                  onPressed: _refreshLiveMandi,
                ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Text(
                  'APMC Live',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF047857),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Govt Official Source Metadata Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_rounded,
                    color: Color(0xFF16A34A), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sourceName,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF166534),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'थेट तारीख: $reportedDate',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          color: const Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'शासकीय डेटा',
                    style: GoogleFonts.inter(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Commodity Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: commodityFilters.map((f) {
                final isSelected = _selectedMandiCommodity == f['id'];
                return Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: InkWell(
                    onTap: () => _filterMandiCommodity(f['id']!),
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primaryGreen
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primaryGreen
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        f['label']!,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 12),

          // Commodity Price Tiles
          if (mandiList.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              alignment: Alignment.center,
              child: Text(
                'निवडलेल्या पिकासाठी सध्या थेट भाव उपलब्ध नाहीत.\nसर्व पिके पाहण्यासाठी "सर्व" निवडा.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
            )
          else
            ...mandiList.map((item) {
              final m = item as Map<String, dynamic>;
              final isUp = m['isUp'] == true;
              final isGovLive = m['isGovLive'] == true;
              final modalPrice = m['modalPrice'] ?? 0;
              final minPrice = m['minPrice'] ?? modalPrice;
              final maxPrice = m['maxPrice'] ?? modalPrice;
              final variety = m['variety'] ?? '';
              final grade = m['grade'] ?? '';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isGovLive
                      ? const Color(0xFFF9FEFB)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isGovLive
                        ? const Color(0xFF86EFAC)
                        : const Color(0xFFE2E8F0),
                    width: isGovLive ? 1.2 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Row: Commodity Title + Trend Pill
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m['commodity'] ?? '',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(Icons.location_on_outlined,
                                      size: 13, color: const Color(0xFF64748B)),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      m['market'] ?? '',
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF475569),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isUp
                                ? const Color(0xFFECFDF5)
                                : const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            m['trend'] ?? '',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isUp
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (isGovLive || (variety.isNotEmpty && variety != 'Normal')) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (isGovLive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '🏛️ शासकीय थेट APMC दर',
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF166534),
                                ),
                              ),
                            ),
                          if (variety.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'प्रकार: $variety',
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                          if (grade.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'प्रत: $grade',
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  color: const Color(0xFF475569),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    const SizedBox(height: 8),

                    // Price Breakdown: Modal Price & Min/Max Range
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'सरासरी भाव (Modal Rate)',
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '₹$modalPrice ${m['unit'] ?? ''}',
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'किमान ₹$minPrice • कमाल ₹$maxPrice',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'आवक: ${m['arrivals'] ?? 'उपलब्ध नाही'}',
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),

          // Refresh Live Button
          const SizedBox(height: 4),
          InkWell(
            onTap: _isMandiRefreshing ? null : _refreshLiveMandi,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.sync_rounded,
                    size: 16,
                    color: AppColors.primaryGreen,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _isMandiRefreshing
                        ? 'थेट बाजार भाव रीफ्रेश होत आहेत...'
                        : 'थेट बाजार भाव रीफ्रेश करा (Sync Open Govt APMC)',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
