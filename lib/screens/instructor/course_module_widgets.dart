// ==========================================================================
// GURUKUL INSTRUCTOR — SHARED MODULE & LESSON UPLOAD BUILDING BLOCKS
// Used by Create Course (create_course_sheet.dart) and Course Builder
// Modules manager (course_builder_page.dart) so module cards and nested
// lesson/upload rows share identical alignment, border radius and spacing.
// Backend contract (live-verified 2026-12-21):
//   CourseModule {id*, title*, description, order, lessons[]}
//   CourseLesson {id*, title*, kind: video|audio|pdf|quiz|text, durationMinutes >= 1,
//                 mediaUrl, order, isPreviewFree, resources[{title, downloadUrl, fileType}]}
//   POST /v1/uploads receives original file bytes with no client-side MB/GB
//   limit (2026-12-21 user decision); URL input is also always offered.
// ==========================================================================

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../farmer/farmer_page_common.dart';

int _moduleSeq = 0;

String newCourseEntityId(String prefix) {
  _moduleSeq++;
  return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_moduleSeq';
}

String courseLessonKindLabel(String kind, String lang) {
  switch (kind) {
    case 'audio':
      return trLang(lang, 'Audio', 'ऑडियो', 'ऑडिओ');
    case 'pdf':
      return trLang(lang, 'PDF document', 'PDF दस्तावेज़', 'PDF कागदपत्र');
    default:
      return trLang(lang, 'Video', 'वीडियो', 'व्हिडिओ');
  }
}

IconData courseLessonKindIcon(String kind) {
  switch (kind) {
    case 'audio':
      return Icons.graphic_eq_rounded;
    case 'pdf':
      return Icons.picture_as_pdf_rounded;
    default:
      return Icons.play_circle_outline_rounded;
  }
}

String mimeTypeForCourseFile(String filename) {
  final ext = filename.contains('.') ? filename.split('.').last.toLowerCase() : '';
  switch (ext) {
    case 'mp4':
      return 'video/mp4';
    case 'mov':
      return 'video/quicktime';
    case 'webm':
      return 'video/webm';
    case 'mkv':
      return 'video/x-matroska';
    case 'mp3':
      return 'audio/mpeg';
    case 'm4a':
    case 'aac':
      return 'audio/mp4';
    case 'wav':
      return 'audio/wav';
    case 'ogg':
      return 'audio/ogg';
    case 'pdf':
      return 'application/pdf';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    default:
      return 'image/jpeg';
  }
}

/// Shared upload helper for a lesson row. Picks via `file_picker` and uploads
/// the original bytes via `POST /v1/uploads` with no client-side MB/GB limit
/// (2026-12-21 user decision). Returns the absolute URL (null on cancel).
Future<String?> pickAndUploadLessonFile(String kind) async {
  final FileType type;
  List<String>? exts;
  switch (kind) {
    case 'audio':
      type = FileType.audio;
      break;
    case 'pdf':
      type = FileType.custom;
      exts = const ['pdf'];
      break;
    default:
      type = FileType.video;
  }
  final files = await FilePicker.pickFiles(type: type, allowedExtensions: exts);
  if (files.isEmpty) return null;
  final file = files.first;
  final bytes = await file.readAsBytes();
  return ApiService.uploadCourseFile(
    bytes: bytes,
    filename: file.name,
    mimeType: mimeTypeForCourseFile(file.name),
  );
}

/// Picks a cover image and uploads the original bytes with no size cap.
Future<String?> pickAndUploadCoverImage() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
  );
  if (files.isEmpty) return null;
  final file = files.first;
  final bytes = await file.readAsBytes();
  return ApiService.uploadCourseFile(
    bytes: bytes,
    filename: file.name,
    mimeType: mimeTypeForCourseFile(file.name),
  );
}

class CourseLessonDraft {
  final String id;
  final TextEditingController titleCtrl;
  final TextEditingController durationCtrl;
  final TextEditingController urlCtrl;
  String kind;
  bool isPreviewFree;
  bool uploading;
  final bool fromServer;

  CourseLessonDraft({
    String? id,
    String title = '',
    String durationMinutes = '10',
    String mediaUrl = '',
    this.kind = 'video',
    this.isPreviewFree = false,
    this.uploading = false,
    this.fromServer = false,
  })  : id = id ?? newCourseEntityId('les'),
        titleCtrl = TextEditingController(text: title),
        durationCtrl = TextEditingController(text: durationMinutes),
        urlCtrl = TextEditingController(text: mediaUrl);

  factory CourseLessonDraft.fromJson(Map<String, dynamic> m) {
    final rawKind = strOf(m, ['kind'], 'video');
    final kind = (rawKind == 'audio' || rawKind == 'pdf' || rawKind == 'video') ? rawKind : 'video';
    final dur = numOf(m, ['durationMinutes'])?.round();
    var mediaUrl = strOf(m, ['mediaUrl']);
    if (mediaUrl.isEmpty && m['resources'] is List) {
      for (final r in (m['resources'] as List).whereType<Map>()) {
        final u = strOf(Map<String, dynamic>.from(r), ['downloadUrl']);
        if (u.isNotEmpty) {
          mediaUrl = u;
          break;
        }
      }
    }
    return CourseLessonDraft(
      id: strOf(m, ['id'], newCourseEntityId('les')),
      title: strOf(m, ['title']),
      durationMinutes: '${dur != null && dur >= 1 ? dur : 10}',
      mediaUrl: mediaUrl,
      kind: kind,
      isPreviewFree: m['isPreviewFree'] == true,
      fromServer: true,
    );
  }

  Map<String, dynamic> toLessonJson(int order) {
    final title = titleCtrl.text.trim();
    final url = urlCtrl.text.trim();
    final dur = (int.tryParse(durationCtrl.text.trim()) ?? 10).clamp(1, 100000);
    return <String, dynamic>{
      'id': id,
      'title': title,
      'kind': kind,
      'durationMinutes': dur,
      if (url.isNotEmpty) 'mediaUrl': url,
      'order': order,
      'isPreviewFree': isPreviewFree,
      if (kind == 'pdf' && url.isNotEmpty)
        'resources': [
          {'title': title, 'downloadUrl': url, 'fileType': 'pdf'},
        ],
    };
  }

  void dispose() {
    titleCtrl.dispose();
    durationCtrl.dispose();
    urlCtrl.dispose();
  }
}

class CourseModuleDraft {
  final String id;
  final TextEditingController titleCtrl;
  final TextEditingController descCtrl;
  final List<CourseLessonDraft> lessons;

  CourseModuleDraft({
    String? id,
    String title = '',
    String description = '',
    List<CourseLessonDraft>? lessons,
  })  : id = id ?? newCourseEntityId('mod'),
        titleCtrl = TextEditingController(text: title),
        descCtrl = TextEditingController(text: description),
        lessons = lessons ?? [];

  factory CourseModuleDraft.fromJson(Map<String, dynamic> m) {
    final lessons = <CourseLessonDraft>[];
    if (m['lessons'] is List) {
      for (final l in (m['lessons'] as List).whereType<Map>()) {
        lessons.add(CourseLessonDraft.fromJson(Map<String, dynamic>.from(l)));
      }
    }
    return CourseModuleDraft(
      id: strOf(m, ['id'], newCourseEntityId('mod')),
      title: strOf(m, ['title']),
      description: strOf(m, ['description']),
      lessons: lessons,
    );
  }

  Map<String, dynamic> toModuleJson(int order) {
    return <String, dynamic>{
      'id': id,
      'title': titleCtrl.text.trim(),
      'description': descCtrl.text.trim(),
      'order': order,
      'lessons': [for (var j = 0; j < lessons.length; j++) lessons[j].toLessonJson(j + 1)],
    };
  }

  void dispose() {
    titleCtrl.dispose();
    descCtrl.dispose();
    for (final l in lessons) {
      l.dispose();
    }
  }
}

String? validateCourseModules(List<CourseModuleDraft> modules, String lang) {
  for (var i = 0; i < modules.length; i++) {
    final m = modules[i];
    if (m.titleCtrl.text.trim().isEmpty) {
      return trLang(lang, 'Enter a name for Module ${i + 1}.',
          'मॉड्यूल ${i + 1} का नाम दर्ज करें।', 'मॉड्यूल ${i + 1} चे नाव टाका.');
    }
    for (var j = 0; j < m.lessons.length; j++) {
      final l = m.lessons[j];
      if (l.titleCtrl.text.trim().isEmpty) {
        return trLang(lang, 'Enter lesson ${j + 1} title in Module ${i + 1}.',
            'मॉड्यूल ${i + 1} में पाठ ${j + 1} का शीर्षक दर्ज करें।', 'मॉड्यूल ${i + 1} मध्ये धडा ${j + 1} चे शीर्षक टाका.');
      }
      if (l.urlCtrl.text.trim().isEmpty && !l.fromServer) {
        return trLang(lang,
            'Upload or paste a ${courseLessonKindLabel(l.kind, lang)} link for lesson ${j + 1} in Module ${i + 1}.',
            'मॉड्यूल ${i + 1} के पाठ ${j + 1} के लिए फ़ाइल अपलोड करें या लिंक पेस्ट करें।',
            'मॉड्यूल ${i + 1} मधील धडा ${j + 1} साठी फाइल अपलोड करा किंवा लिंक पेस्ट करा.');
      }
    }
  }
  return null;
}

class CourseLessonDraftEditor extends StatelessWidget {
  final CourseLessonDraft draft;
  final int number;
  final String lang;
  final Color accent;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  const CourseLessonDraftEditor({
    super.key,
    required this.draft,
    required this.number,
    required this.lang,
    required this.accent,
    required this.onChanged,
    this.onRemove,
  });

  Future<void> _pick(BuildContext context) async {
    if (draft.uploading) return;
    final label = courseLessonKindLabel(draft.kind, lang);
    draft.uploading = true;
    onChanged();
    try {
      final url = await pickAndUploadLessonFile(draft.kind);
      if (!context.mounted) return;
      if (url != null && url.isNotEmpty) {
        draft.urlCtrl.text = url;
        farmerToast(context,
            trLang(lang, '$label uploaded.', '$label अपलोड हो गया।', '$label अपलोड झाले.'),
            accent);
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        farmerToast(context, e.message, Colors.red.shade700);
      }
    } catch (_) {
      if (context.mounted) {
        farmerToast(
          context,
          trLang(lang, 'Upload failed — please try again or paste a link.', 'अपलोड विफल — पुनः प्रयास करें या लिंक पेस्ट करें।',
              'अपलोड अयशस्वी — पुन्हा प्रयत्न करा किंवा लिंक पेस्ट करा.'),
          Colors.red.shade700,
        );
      }
    } finally {
      if (context.mounted) {
        draft.uploading = false;
        onChanged();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kindLabel = courseLessonKindLabel(draft.kind, lang);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(courseLessonKindIcon(draft.kind), size: 17, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${trLang(lang, 'Lesson', 'पाठ', 'धडा')} $number · $kindLabel',
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                ),
              ),
              if (onRemove != null)
                IconButton(
                  tooltip: trLang(lang, 'Remove lesson', 'पाठ हटाएं', 'धडा काढा'),
                  onPressed: onRemove,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.close_rounded, size: 17, color: Colors.red.shade400),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: draft.titleCtrl,
            onChanged: (_) => onChanged(),
            decoration: farmerInputDeco(
              trLang(lang, 'Lesson title *', 'पाठ शीर्षक *', 'धडा शीर्षक *'),
              hint: trLang(lang, 'Enter lesson title', 'पाठ का नाम लिखें', 'धड्याचे नाव लिहा'),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String>(
                  key: ValueKey('kind_${draft.id}_${draft.kind}'),
                  initialValue: draft.kind,
                  isExpanded: true,
                  decoration: farmerInputDeco(trLang(lang, 'Type', 'प्रकार', 'प्रकार')),
                  items: [
                    DropdownMenuItem(value: 'video', child: Text('Video', style: GoogleFonts.inter(fontSize: 12))),
                    DropdownMenuItem(value: 'audio', child: Text('Audio', style: GoogleFonts.inter(fontSize: 12))),
                    DropdownMenuItem(value: 'pdf', child: Text('PDF', style: GoogleFonts.inter(fontSize: 12))),
                  ],
                  onChanged: draft.uploading
                      ? null
                      : (v) {
                          if (v != null) {
                            draft.kind = v;
                            onChanged();
                          }
                        },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: draft.durationCtrl,
                  keyboardType: TextInputType.number,
                  decoration: farmerInputDeco(trLang(lang, 'Minutes', 'मिनट', 'मिनिटे'), hint: '10'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                side: BorderSide(color: accent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
              ),
              onPressed: draft.uploading ? null : () => _pick(context),
              icon: draft.uploading
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                    )
                  : Icon(Icons.upload_file_rounded, size: 17, color: accent),
              label: Text(
                draft.uploading
                    ? trLang(lang, 'Uploading…', 'अपलोड हो रहा है…', 'अपलोड होत आहे…')
                    : trLang(lang, 'Upload $kindLabel', '$kindLabel अपलोड करें', '$kindLabel अपलोड करा'),
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: draft.urlCtrl,
            onChanged: (_) => onChanged(),
            decoration: farmerInputDeco(
              trLang(lang, 'Media link (or upload above)', 'मीडिया लिंक (या ऊपर अपलोड करें)', 'मीडिया लिंक (किंवा वर अपलोड करा)'),
              hint: trLang(lang, 'Paste $kindLabel URL here', '$kindLabel URL यहाँ पेस्ट करें', '$kindLabel URL येथे पेस्ट करा'),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            trLang(lang, 'Upload a file or paste a media link',
                'फ़ाइल अपलोड करें या मीडिया लिंक पेस्ट करें',
                'फाइल अपलोड करा किंवा मीडिया लिंक पेस्ट करा'),
            style: GoogleFonts.inter(fontSize: 9.5, color: const Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }
}

class CourseModuleDraftEditor extends StatelessWidget {
  final CourseModuleDraft module;
  final int number;
  final String lang;
  final Color accent;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  const CourseModuleDraftEditor({
    super.key,
    required this.module,
    required this.number,
    required this.lang,
    required this.accent,
    required this.onChanged,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${trLang(lang, 'Module', 'मॉड्यूल', 'मॉड्यूल')} $number',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: accent),
                ),
              ),
              const Spacer(),
              if (onRemove != null)
                IconButton(
                  tooltip: trLang(lang, 'Remove module', 'मॉड्यूल हटाएं', 'मॉड्यूल काढा'),
                  onPressed: onRemove,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red.shade400),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: module.titleCtrl,
            onChanged: (_) => onChanged(),
            decoration: farmerInputDeco(
              trLang(lang, 'Module name *', 'मॉड्यूल का नाम *', 'मॉड्यूलचे नाव *'),
              hint: trLang(lang, 'Enter module name', 'मॉड्यूल का नाम लिखें', 'मॉड्यूलचे नाव लिहा'),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: module.descCtrl,
            onChanged: (_) => onChanged(),
            decoration: farmerInputDeco(
              trLang(lang, 'Module description (optional)', 'मॉड्यूल विवरण (वैकल्पिक)', 'मॉड्यूल तपशील (ऐच्छिक)'),
              hint: trLang(lang, 'Short module summary', 'मॉड्यूल का संक्षिप्त विवरण', 'मॉड्यूलचा थोडक्यात तपशील'),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.menu_book_outlined, size: 15, color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '${trLang(lang, 'Lessons / Uploads', 'पाठ / अपलोड', 'धडे / अपलोड')} (${module.lessons.length})',
                  style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w800, color: const Color(0xFF334155)),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  module.lessons.add(CourseLessonDraft());
                  onChanged();
                },
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text(trLang(lang, 'Add lesson', 'पाठ जोड़ें', 'धडा जोडा'),
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          for (var j = 0; j < module.lessons.length; j++) ...[
            const SizedBox(height: 8),
            Builder(
              builder: (_) {
                final lesson = module.lessons[j];
                return CourseLessonDraftEditor(
                  key: ValueKey(lesson.id),
                  draft: lesson,
                  number: j + 1,
                  lang: lang,
                  accent: accent,
                  onChanged: onChanged,
                  onRemove: () {
                    module.lessons.remove(lesson);
                    onChanged();
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
