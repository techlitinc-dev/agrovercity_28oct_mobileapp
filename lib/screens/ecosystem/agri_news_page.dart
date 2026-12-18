// ==========================================================================
// ECOSYSTEM PAGE (docs/01 §2.3) — Agriculture News & Audio
// Web parity: /community/news (AgriNewsChannelsView.tsx) — 2026-12-18 user
// decision: only Agri News / Videos / Blogs remain. Live Channels, Expert
// Talks and Workshops were removed (tabs, feeds, register/enroll/remind
// actions and their APIs) — app-only deviation from the web's 6 tabs.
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
  static const _tabIds = ['news', 'videos', 'blogs'];

  int _tab = 0;
  bool _loading = true;
  final Map<String, List<Map<String, dynamic>>> _feeds = {};
  final Set<String> _likedBlogs = {};
  final Set<String> _savedBlogs = {};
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
    ]);
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < _tabIds.length; i++) {
        _feeds[_tabIds[i]] = results[i];
      }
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

  @override
  Widget build(BuildContext context) {
    return FarmerPageScaffold(
      context: context,
      onRefresh: _load,
      lang: widget.lang,
      title: trLang(widget.lang, 'Agriculture News & Audio', 'कृषि समाचार और ऑडियो', 'कृषी बातम्या व ऑडिओ'),
      subtitle: trLang(
        widget.lang,
        'News, videos & blogs',
        'समाचार, वीडियो और ब्लॉग',
        'बातम्या, व्हिडिओ व ब्लॉग',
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

}
