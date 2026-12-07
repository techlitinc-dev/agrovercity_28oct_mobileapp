// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Agriculture News & Audio
// Web parity: /community/news (AgriNewsChannelsView.tsx) — tabs Agri News /
// Videos / Blogs / Live Channels / Expert Talks / Workshops with like,
// bookmark, share, register, enroll & remind actions.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

class AgriNewsPage extends StatefulWidget {
  final String lang;
  const AgriNewsPage({super.key, this.lang = 'en'});

  @override
  State<AgriNewsPage> createState() => _AgriNewsPageState();
}

class _AgriNewsPageState extends State<AgriNewsPage> {
  static const Color _accent = Color(0xFF4F46E5);
  static const _tabIds = ['news', 'videos', 'blogs', 'channels', 'talks', 'workshops'];

  int _tab = 0;
  bool _loading = true;
  final Map<String, List<Map<String, dynamic>>> _feeds = {};
  final Set<String> _likedBlogs = {};
  final Set<String> _savedBlogs = {};
  final Set<String> _registeredTalks = {};
  final Set<String> _enrolledWorkshops = {};
  String? _busyId;
  String? _sharedId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getContentFeed('news'),
      ApiService.getContentFeed('videos'),
      ApiService.getContentFeed('blogs'),
      ApiService.getContentFeed('channels'),
      ApiService.getContentFeed('talks'),
      ApiService.getContentFeed('workshops'),
      ApiService.getContentFeed('schedule'),
    ]);
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < _tabIds.length; i++) {
        _feeds[_tabIds[i]] = results[i];
      }
      _feeds['schedule'] = results[6];
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _rows => _feeds[_tabIds[_tab]] ?? [];

  void _flash(bool ok, String okText, [String? errText]) {
    farmerToast(context, ok ? okText : (errText ?? okText),
        ok ? const Color(0xFF059669) : Colors.red.shade700);
  }

  Future<void> _share(Map<String, dynamic> item, String fallbackId) async {
    final id = strOf(item, ['id'], fallbackId);
    final link = strOf(item, ['link', 'url'],
        'https://agrovercity.in/community/news?article=${Uri.encodeQueryComponent(id)}');
    await Clipboard.setData(ClipboardData(text: link));
    setState(() => _sharedId = id);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && _sharedId == id) setState(() => _sharedId = null);
    });
    _flash(true, trLang(widget.lang, 'Link copied — share it with fellow farmers!',
        'लिंक कॉपी हुई — किसान भाइयों के साथ साझा करें!', 'लिंक कॉपी झाली — शेतकरी मित्रांसोबत शेअर करा!'));
  }

  Future<void> _blogAction(String id, String action) async {
    setState(() => _busyId = id);
    final ok = await ApiService.blogAction(id, action);
    if (!mounted) return;
    setState(() {
      _busyId = null;
      if (ok) {
        if (action == 'like') _likedBlogs.add(id);
        if (action == 'bookmark') _savedBlogs.add(id);
      }
    });
    _flash(ok,
        action == 'like'
            ? trLang(widget.lang, 'Blog liked — the author and community thank you!',
                'ब्लॉग पसंद किया — लेखक और समुदाय धन्यवाद देते हैं!', 'ब्लॉग आवडला — लेखक व समुदाय आभारी आहेत!')
            : trLang(widget.lang, 'Saved to your bookmarks.', 'आपके बुकमार्क में सहेजा गया।', 'तुमच्या बुकमार्कमध्ये जतन केले.'),
        ok
            ? ''
            : trLang(widget.lang, 'Action failed — please try again.', 'कार्य विफल — फिर प्रयास करें।', 'कृती अयशस्वी — पुन्हा प्रयत्न करा.'));
  }

  Future<void> _registerTalk(String id) async {
    setState(() => _busyId = id);
    final ok = await ApiService.registerExpertTalk(id);
    if (!mounted) return;
    setState(() {
      _busyId = null;
      if (ok) _registeredTalks.add(id);
    });
    _flash(ok,
        trLang(widget.lang, 'Registered for the expert talk — a reminder is sent before it goes live.',
            'विशेषज्ञ वार्तालाप के लिए पंजीकृत — लाइव से पहले रिमाइंडर भेजा जाएगा।',
            'तज्ज्ञ संवादासाठी नोंदणी झाली — लाइव्हपूर्वी स्मरणपत्र पाठवले जाईल.'),
        ok ? '' : trLang(widget.lang, 'Registration failed — please try again.', 'पंजीकरण विफल — फिर प्रयास करें।', 'नोंदणी अयशस्वी — पुन्हा प्रयत्न करा.'));
  }

  Future<void> _enroll(String id, String title) async {
    setState(() => _busyId = id);
    final ok = await ApiService.enrollWorkshop(id);
    if (!mounted) return;
    setState(() {
      _busyId = null;
      if (ok) _enrolledWorkshops.add(id);
    });
    _flash(ok,
        trLang(widget.lang, 'Enrolled in "$title". Joining details are sent to your registered number.',
            '"$title" में नामांकन हुआ। जुड़ने की जानकारी आपके नंबर पर भेजी गई।',
            '"$title" मध्ये नाव नोंदवले. सामील होण्याचे तपशील तुमच्या क्रमांकावर पाठवले जातील.'),
        ok ? '' : trLang(widget.lang, 'Enrollment failed — please try again.', 'नामांकन विफल — फिर प्रयास करें।', 'नाव नोंदवणे अयशस्वी — पुन्हा प्रयत्न करा.'));
  }

  Future<void> _remind(String id) async {
    setState(() => _busyId = id);
    final ok = await ApiService.remindBroadcast(id);
    if (!mounted) return;
    setState(() => _busyId = null);
    _flash(ok,
        trLang(widget.lang, 'Reminder set for this broadcast.', 'इस प्रसारण के लिए रिमाइंडर सेट हुआ।', 'या प्रसारणासाठी स्मरणपत्र सेट झाले.'),
        ok ? '' : trLang(widget.lang, 'Could not set the reminder.', 'रिमाइंडर सेट नहीं हुआ।', 'स्मरणपत्र सेट झाले नाही.'));
  }

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Agriculture News & Audio', 'कृषि समाचार और ऑडियो', 'कृषी बातम्या व ऑडिओ'),
      subtitle: trLang(
        widget.lang,
        'News, videos, blogs, live channels, expert talks & workshops',
        'समाचार, वीडियो, ब्लॉग, लाइव चैनल, विशेषज्ञ वार्ता और कार्यशालाएं',
        'बातम्या, व्हिडिओ, ब्लॉग, लाइव्ह चॅनेल, तज्ज्ञ संवाद व कार्यशाळा',
      ),
      icon: Icons.headset_mic_rounded,
      iconColor: _accent,
      child: _loading
          ? Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(trLang(widget.lang, 'Loading…', 'लोड हो रहा है…', 'लोड होत आहे…'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF94A3B8))),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (i, label) in [
                        (0, trLang(widget.lang, 'Agri News', 'कृषि समाचार', 'कृषी बातम्या')),
                        (1, trLang(widget.lang, 'Videos', 'वीडियो', 'व्हिडिओ')),
                        (2, trLang(widget.lang, 'Blogs', 'ब्लॉग', 'ब्लॉग')),
                        (3, trLang(widget.lang, 'Live Channels', 'लाइव चैनल', 'लाइव्ह चॅनेल')),
                        (4, trLang(widget.lang, 'Expert Talks', 'विशेषज्ञ वार्ता', 'तज्ज्ञ संवाद')),
                        (5, trLang(widget.lang, 'Workshops', 'कार्यशालाएं', 'कार्यशाळा')),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GestureDetector(
                            onTap: () => setState(() => _tab = i),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                              decoration: BoxDecoration(
                                color: _tab == i ? _accent : Colors.white,
                                border: Border.all(color: _tab == i ? _accent : const Color(0xFFE2E8F0)),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(label,
                                  style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: _tab == i ? Colors.white : const Color(0xFF64748B))),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_tab == 0) _newsTab(),
                if (_tab == 1) _videosTab(),
                if (_tab == 2) _blogsTab(),
                if (_tab == 3) _channelsTab(),
                if (_tab == 4) _talksTab(),
                if (_tab == 5) _workshopsTab(),
              ],
            ),
    );
  }

  Widget _emptyNote(String text) => farmerCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(text,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF94A3B8))),
        ),
      );

  // 1. Agri News
  Widget _newsTab() {
    if (_rows.isEmpty) {
      return _emptyNote(trLang(widget.lang, 'No news articles available right now.',
          'अभी कोई समाचार लेख उपलब्ध नहीं।', 'सध्या कोणतेही बातमी लेख उपलब्ध नाहीत.'));
    }
    return Column(
      children: _rows.asMap().entries.map((e) {
        final item = e.value;
        final id = strOf(item, ['id'], 'news-${e.key}');
        final shared = _sharedId == id;
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  farmerStatusChip(strOf(item, ['category', 'tag'], 'Agri Update').toUpperCase(), _accent),
                  const Spacer(),
                  Text(strOf(item, ['publishedAt', 'createdAt', 'time'], trLang(widget.lang, 'Recently', 'हाल ही में', 'नुकतीच')).split('T').first,
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8))),
                ],
              ),
              const SizedBox(height: 6),
              Text(strOf(item, ['title', 'headline'], 'Untitled'),
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              const SizedBox(height: 4),
              Text(strOf(item, ['summary', 'body', 'description']),
                  style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF475569))),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${trLang(widget.lang, 'Source', 'स्रोत', 'स्रोत')}: ${strOf(item, ['source', 'author'], trLang(widget.lang, 'Agrovercity Desk', 'एग्रोवर्सिटी डेस्क', 'अ‍ॅग्रोव्हर्सिटी डेस्क'))}',
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _share(item, 'news-${e.key}'),
                    icon: Icon(shared ? Icons.check_rounded : Icons.share_rounded, size: 12),
                    label: Text(shared
                        ? trLang(widget.lang, 'Copied', 'कॉपी हुई', 'कॉपी झाली')
                        : trLang(widget.lang, 'Share', 'शेयर', 'शेअर')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: shared ? const Color(0xFF059669) : const Color(0xFF64748B),
                      side: BorderSide(color: shared ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      textStyle: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 2. Videos
  Widget _videosTab() {
    if (_rows.isEmpty) {
      return _emptyNote(trLang(widget.lang, 'No videos published yet.', 'अभी कोई वीडियो प्रकाशित नहीं।', 'अजून कोणतेही व्हिडिओ प्रसिद्ध नाहीत.'));
    }
    return Column(
      children: _rows.map((v) {
        final thumb = strOf(v, ['thumbnailUrl', 'thumbnail', 'poster']);
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 110,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (thumb.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(thumb, width: double.infinity, height: 110,
                            fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
                      )
                    else
                      const Icon(Icons.play_arrow_rounded, size: 34, color: Color(0xFF475569)),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(strOf(v, ['duration', 'length'], 'video'),
                            style: GoogleFonts.inter(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(strOf(v, ['title'], trLang(widget.lang, 'Untitled video', 'बिना शीर्षक वीडियो', 'शीर्षकविरहित व्हिडिओ')),
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF0F172A))),
              Text(
                '${strOf(v, ['channel', 'source'], trLang(widget.lang, 'Agrovercity TV', 'एग्रोवर्सिटी टीवी', 'अ‍ॅग्रोव्हर्सिटी टीव्ही'))} · ${v['views'] ?? v['viewCount'] ?? 0} ${trLang(widget.lang, 'views', 'व्यूज़', 'व्ह्यूज')}',
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 3. Blogs
  Widget _blogsTab() {
    if (_rows.isEmpty) {
      return _emptyNote(trLang(widget.lang, 'No blog posts yet.', 'अभी कोई ब्लॉग पोस्ट नहीं।', 'अजून कोणतीही ब्लॉग पोस्ट नाही.'));
    }
    return Column(
      children: _rows.asMap().entries.map((e) {
        final b = e.value;
        final id = strOf(b, ['id'], '${e.key}');
        final liked = _likedBlogs.contains(id);
        final saved = _savedBlogs.contains(id);
        final shared = _sharedId == id;
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  farmerStatusChip(strOf(b, ['category', 'tag'], 'Blog').toUpperCase(), const Color(0xFF059669)),
                  const Spacer(),
                  Text(
                    '${strOf(b, ['author', 'authorName'], trLang(widget.lang, 'Community', 'समुदाय', 'समुदाय'))} · ${strOf(b, ['publishedAt', 'createdAt'], '—').split('T').first}',
                    style: GoogleFonts.inter(fontSize: 9, color: const Color(0xFF94A3B8)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(strOf(b, ['title'], trLang(widget.lang, 'Untitled post', 'बिना शीर्षक पोस्ट', 'शीर्षकविरहित पोस्ट')),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              const SizedBox(height: 4),
              Text(strOf(b, ['excerpt', 'summary', 'body']),
                  maxLines: 3, overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 10.5, height: 1.4, color: const Color(0xFF475569))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _actionChip(
                    icon: Icons.favorite_rounded,
                    label: '${liked ? trLang(widget.lang, 'Liked', 'पसंद किया', 'आवडले') : trLang(widget.lang, 'Like', 'पसंद', 'आवड')} (${b['likes'] ?? b['likeCount'] ?? (liked ? 1 : 0)})',
                    active: liked,
                    activeColor: const Color(0xFFE11D48),
                    onTap: (_busyId == id || liked) ? null : () => _blogAction(id, 'like'),
                  ),
                  _actionChip(
                    icon: Icons.bookmark_rounded,
                    label: saved ? trLang(widget.lang, 'Saved', 'सहेजा', 'जतन केले') : trLang(widget.lang, 'Bookmark', 'बुकमार्क', 'बुकमार्क'),
                    active: saved,
                    activeColor: _accent,
                    onTap: (_busyId == id || saved) ? null : () => _blogAction(id, 'bookmark'),
                  ),
                  _actionChip(
                    icon: shared ? Icons.check_rounded : Icons.share_rounded,
                    label: shared ? trLang(widget.lang, 'Copied', 'कॉपी हुई', 'कॉपी झाली') : trLang(widget.lang, 'Share', 'शेयर', 'शेअर'),
                    active: shared,
                    activeColor: const Color(0xFF059669),
                    onTap: () => _share(b, 'blog-${e.key}'),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _actionChip({
    required IconData icon,
    required String label,
    required bool active,
    required Color activeColor,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? activeColor.withValues(alpha: 0.08) : Colors.white,
          border: Border.all(color: active ? activeColor.withValues(alpha: 0.4) : const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: active ? activeColor : const Color(0xFF64748B)),
            const SizedBox(width: 4),
            Text(label,
                style: GoogleFonts.inter(
                    fontSize: 10, fontWeight: FontWeight.bold, color: active ? activeColor : const Color(0xFF64748B))),
          ],
        ),
      ),
    );
  }

  // 4. Live Channels
  Widget _channelsTab() {
    final channels = _feeds['channels'] ?? [];
    final schedule = _feeds['schedule'] ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF312E81), Color(0xFF1E293B)]),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.tv_rounded, size: 20, color: Color(0xFFA5B4FC)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trLang(widget.lang, "LIVE MANDI RADIO & TV BULLETIN (मराठी / हिन्दी)",
                          'लाइव मंडी रेडियो और टीवी बुलेटिन (मराठी / हिन्दी)', 'लाइव्ह मंडी रेडिओ व टीव्ही बुलेटिन (मराठी / हिन्दी)'),
                      style: GoogleFonts.inter(fontSize: 8.5, fontWeight: FontWeight.bold, color: const Color(0xFFA5B4FC)),
                    ),
                    Text(
                      schedule.isNotEmpty
                          ? strOf(schedule.first, ['title', 'program'],
                              trLang(widget.lang, "Today's Scheduled Broadcasts", 'आज के निर्धारित प्रसारण', 'आजचे नियोजित प्रसारण'))
                          : trLang(widget.lang, "Today's Scheduled Broadcasts", 'आज के निर्धारित प्रसारण', 'आजचे नियोजित प्रसारण'),
                      style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (channels.isEmpty)
          _emptyNote(trLang(widget.lang, 'No channels are live right now.', 'अभी कोई चैनल लाइव नहीं है।', 'सध्या कोणतेही चॅनेल लाइव्ह नाही.'))
        else
          ...channels.map((c) => farmerCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(strOf(c, ['name', 'title'], trLang(widget.lang, 'Channel', 'चैनल', 'चॅनेल')),
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                        ),
                        farmerStatusChip(strOf(c, ['status'], 'live').toUpperCase(), const Color(0xFF059669)),
                      ],
                    ),
                    Text(
                      '${strOf(c, ['description', 'tagline'], trLang(widget.lang, 'Vernacular agri broadcast', 'क्षेत्रीय कृषि प्रसारण', 'प्रादेशिक कृषी प्रसारण'))} · ${strOf(c, ['language', 'languages'], 'hi')}',
                      style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF64748B)),
                    ),
                    Text(
                      '${c['listeners'] ?? c['subscribers'] ?? c['followers'] ?? 0} ${trLang(widget.lang, 'followers', 'फॉलोअर्स', 'फॉलोअर्स')}',
                      style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              )),
        if (schedule.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.schedule_rounded, size: 15, color: Color(0xFF94A3B8)),
            const SizedBox(width: 6),
            Text(trLang(widget.lang, 'Upcoming Broadcasts', 'आगामी प्रसारण', 'आगामी प्रसारण'),
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          ]),
          const SizedBox(height: 6),
          ...schedule.take(6).toList().asMap().entries.map((e) {
            final s = e.value;
            final id = strOf(s, ['id', 'bcastId'], '${e.key}');
            return farmerCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(strOf(s, ['title', 'program'], trLang(widget.lang, 'Broadcast', 'प्रसारण', 'प्रसारण')),
                            style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B))),
                        Text(
                          strOf(s, ['startsAt', 'startTime', 'scheduledAt'], trLang(widget.lang, 'Schedule TBA', 'समय घोषित नहीं', 'वेळ जाहीर नाही')).split('T').join(' ').split('.').first,
                          style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _busyId == id ? null : () => _remind(id),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEEF2FF),
                      foregroundColor: _accent,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      textStyle: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                          side: const BorderSide(color: Color(0xFFC7D2FE))),
                    ),
                    child: Text(trLang(widget.lang, 'Remind Me', 'मुझे याद दिलाएं', 'मला आठवण करून द्या')),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  // 5. Expert Talks
  Widget _talksTab() {
    if (_rows.isEmpty) {
      return _emptyNote(trLang(widget.lang, 'No expert talks scheduled — check back soon.',
          'कोई विशेषज्ञ वार्ता निर्धारित नहीं — जल्द वापस देखें।', 'कोणताही तज्ज्ञ संवाद नियोजित नाही — लवकरच पुन्हा पहा.'));
    }
    return Column(
      children: _rows.toList().asMap().entries.map((e) {
        final t = e.value;
        final id = strOf(t, ['id'], '${e.key}');
        final registered = _registeredTalks.contains(id);
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.mic_rounded, size: 14, color: _accent),
                const SizedBox(width: 5),
                farmerStatusChip(strOf(t, ['topic', 'category'], 'Expert Talk').toUpperCase(), _accent),
              ]),
              const SizedBox(height: 6),
              Text(strOf(t, ['title'], trLang(widget.lang, 'Expert session', 'विशेषज्ञ सत्र', 'तज्ज्ञ सत्र')),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              const SizedBox(height: 3),
              Text(
                '${strOf(t, ['speaker', 'expertName'], trLang(widget.lang, 'Agrovercity Expert Panel', 'एग्रोवर्सिटी विशेषज्ञ पैनल', 'अ‍ॅग्रोव्हर्सिटी तज्ज्ञ पॅनेल'))} · ${strOf(t, ['startsAt', 'scheduledAt', 'date'], trLang(widget.lang, 'Schedule TBA', 'समय घोषित नहीं', 'वेळ जाहीर नाही')).split('T').first}',
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
              ),
              Text(
                '${t['registrations'] ?? t['registeredCount'] ?? 0} ${trLang(widget.lang, 'farmers registered', 'किसान पंजीकृत', 'शेतकरी नोंदणीकृत')}',
                style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF94A3B8)),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (_busyId == id || registered) ? null : () => _registerTalk(id),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: registered ? const Color(0xFFECFDF5) : _accent,
                    foregroundColor: registered ? const Color(0xFF059669) : Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(registered
                      ? trLang(widget.lang, '✓ Registered', '✓ पंजीकृत', '✓ नोंदणीकृत')
                      : trLang(widget.lang, 'Register Free', 'मुफ्त पंजीकरण', 'मोफत नोंदणी')),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // 6. Workshops
  Widget _workshopsTab() {
    if (_rows.isEmpty) {
      return _emptyNote(trLang(
        widget.lang,
        'No workshops scheduled in your district yet — new batches open every month.',
        'आपके ज़िले में अभी कोई कार्यशाला नहीं — हर महीने नए बैच खुलते हैं।',
        'तुमच्या जिल्ह्यात अजून कार्यशाळा नाही — दर महिन्याला नवीन बॅच सुरू होतात.',
      ));
    }
    return Column(
      children: _rows.toList().asMap().entries.map((e) {
        final w = e.value;
        final id = strOf(w, ['id'], '${e.key}');
        final enrolled = _enrolledWorkshops.contains(id);
        final capacity = w['capacity'] is num ? w['capacity'] as num : (w['seatsTotal'] is num ? w['seatsTotal'] as num : 0);
        final filled = w['enrolled'] is num ? w['enrolled'] as num : (w['seatsFilled'] is num ? w['seatsFilled'] as num : 0);
        final seatsLeft = capacity - filled;
        return farmerCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.school_rounded, size: 14, color: Color(0xFF059669)),
                const SizedBox(width: 5),
                farmerStatusChip(strOf(w, ['category', 'topic'], 'Hands-on Workshop').toUpperCase(), const Color(0xFF059669)),
              ]),
              const SizedBox(height: 6),
              Text(strOf(w, ['title'], trLang(widget.lang, 'Workshop', 'कार्यशाला', 'कार्यशाळा')),
                  style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              const SizedBox(height: 3),
              Text(
                [
                  strOf(w, ['district', 'location']),
                  strOf(w, ['startsAt', 'date', 'scheduledAt']).split('T').first,
                  if (capacity > 0) '$seatsLeft ${trLang(widget.lang, 'seats left', 'सीटें बची', 'जागा शिल्लक')}',
                ].where((x) => x.isNotEmpty).join(' · '),
                style: GoogleFonts.inter(fontSize: 10, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: (_busyId == id || enrolled) ? null : () => _enroll(id, strOf(w, ['title'], 'Workshop')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: enrolled ? const Color(0xFFECFDF5) : const Color(0xFF059669),
                    foregroundColor: enrolled ? const Color(0xFF059669) : Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    textStyle: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(enrolled
                      ? trLang(widget.lang, '✓ Enrolled', '✓ नामांकित', '✓ नाव नोंदवले')
                      : trLang(widget.lang, 'Enroll Free', 'मुफ्त नामांकन', 'मोफत नाव नोंदवा')),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
