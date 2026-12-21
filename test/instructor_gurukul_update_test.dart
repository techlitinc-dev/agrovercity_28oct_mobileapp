// ignore_for_file: depend_on_referenced_packages

import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';

import 'package:agrovercity_mobile/models/user_model.dart';
import 'package:agrovercity_mobile/screens/instructor/certificate_preview_page.dart';
import 'package:agrovercity_mobile/screens/instructor/course_builder_page.dart';
import 'package:agrovercity_mobile/screens/instructor/create_course_sheet.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_router.dart';
import 'package:agrovercity_mobile/screens/instructor/instructor_tools_pages.dart';
import 'package:agrovercity_mobile/screens/instructor/student_chat_desk_page.dart';
import 'package:agrovercity_mobile/screens/chat/chat_thread_page.dart';

base class _FakePlatformFile extends PlatformFile {
  @override
  final String name;
  final Uint8List _bytes;
  final int? reportedSize;

  _FakePlatformFile(this.name, List<int> bytes, {this.reportedSize})
      : _bytes = Uint8List.fromList(bytes);

  @override
  Uri get uri => Uri.file('/tmp/fake_picker/$name');

  @override
  XFile get xFile => XFile.fromData(_bytes, name: name);

  @override
  int? lengthSync() => reportedSize ?? _bytes.length;

  @override
  Future<int?> length() async => lengthSync();

  @override
  Future<Uint8List> readAsBytes() async => _bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(_bytes);
}

class _FakeFilePicker extends FilePickerPlatform with MockPlatformInterfaceMixin {
  final List<List<PlatformFile>> queued = [];
  final List<FileType> requestedTypes = [];
  final List<List<String>?> requestedExts = [];

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    requestedTypes.add(type);
    requestedExts.add(allowedExtensions);
    if (queued.isEmpty) return <PlatformFile>[];
    return queued.removeAt(0);
  }
}

class _FakeUrlLauncher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final List<String> launched = [];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) async {
    launched.add(url);
    return true;
  }

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fakeAccess =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJpbnN0LTEiLCJ0eXBlIjoiYWNjZXNzIiwiZXhwIjo0MDAwMDAwMDAwLCJpYXQiOjE3MDAwMDAwMDB9.testsig';
  const sha =
      '9bd60e552ba66dae3c8524c275bb1d9711779631b0709190f9b6aafeb7ad2676';

  late _FakeFilePicker fakePicker;
  late _FakeUrlLauncher fakeLauncher;

  setUp(() {
    final origPicker = FilePickerPlatform.instance;
    final origLauncher = UrlLauncherPlatform.instance;
    fakePicker = _FakeFilePicker();
    fakeLauncher = _FakeUrlLauncher();
    FilePickerPlatform.instance = fakePicker;
    UrlLauncherPlatform.instance = fakeLauncher;
    addTearDown(() {
      FilePickerPlatform.instance = origPicker;
      UrlLauncherPlatform.instance = origLauncher;
    });
  });

  http.Response jsonResp(Object? body, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Map<String, Object> initialPrefs() {
    final user = UserModel(
      id: 'inst-1',
      name: 'Test Instructor',
      phone: '+919999999999',
      activeProfile: 'instructor',
      linkedProfiles: const ['instructor'],
    );
    return {
      'agrovercity_access_token': fakeAccess,
      'agrovercity_user': jsonEncode(user.toJson()),
    };
  }

  Future<void> hideSnack(WidgetTester tester) async {
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first)).hideCurrentSnackBar();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> dismissMenus(WidgetTester tester) async {
    for (var i = 0; i < 4 && find.byType(DropdownMenuItem).evaluate().isNotEmpty; i++) {
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> selectDropdown(WidgetTester tester, String fieldLabel, String itemText) async {
    final dd = find.widgetWithText(DropdownButtonFormField<String>, fieldLabel).first;
    await tester.ensureVisible(dd);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(dd);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text(itemText).last);
    await tester.pump(const Duration(milliseconds: 300));
    await dismissMenus(tester);
  }

  Future<void> tapVis(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(f);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> pumpWithMock(
    WidgetTester tester,
    Widget home,
    MockClient mock, {
    required Future<void> Function() act,
    Size size = const Size(1100, 2600),
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs());
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(home: home));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await act();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }, () => mock);
  }

  group('Create Course sheet — Other language, uploads, modules, validation', () {
    Widget sheetHost() {
      return Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => InstructorCreateCourseSheet.show(ctx, lang: 'en'),
              child: const Text('Open sheet'),
            ),
          ),
        ),
      );
    }

    testWidgets('Other language, Add Module, module-wise PDF upload + audio URL build full payload',
        (tester) async {
      Map<String, dynamic>? createdBody;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/uploads') {
          expect(req.bodyBytes.length, greaterThan(20));
          return jsonResp([
            {'url': '/local-uploads/qa-lesson.pdf'},
          ], 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/courses') {
          createdBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          return jsonResp({'id': 'crs-new', 'status': 'pendingReview', 'title': createdBody!['title']}, 201);
        }
        if (req.method == 'PUT' && req.url.path == '/v1/courses/crs-new') {
          return jsonResp({'id': 'crs-new', 'status': 'pendingReview'}, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/courses/crs-new') {
          return jsonResp({'id': 'crs-new', 'status': 'pendingReview', 'modules': createdBody?['modules']}, 200);
        }
        return jsonResp({'data': []}, 200);
      });

      await pumpWithMock(tester, sheetHost(), mock, act: () async {
        await tapVis(tester, find.text('Open sheet'));
        await tester.pump(const Duration(milliseconds: 400));

        // Other language reveals custom field and blocks submit while blank.
        await selectDropdown(tester, 'Language', 'Other (write your own)');
        expect(find.widgetWithText(TextField, 'Custom language *'), findsOneWidget);

        await tester.enterText(find.widgetWithText(TextField, 'Course title *'), 'Punjabi Sikh Farming');
        await tester.pump(const Duration(milliseconds: 150));
        FilledButton submitBtn = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Create Course'));
        expect(submitBtn.onPressed, isNull, reason: 'empty custom language must disable Create');

        await tester.enterText(find.widgetWithText(TextField, 'Custom language *'), 'Punjabi');
        await tester.enterText(find.widgetWithText(TextField, 'Cover image URL (optional)'), 'https://img.example.com/cover.png');
        await tester.pump(const Duration(milliseconds: 200));

        // Add Module -> module name -> Add lesson -> PDF upload via file_picker.
        await tapVis(tester, find.text('Add Module').first);
        await tester.enterText(find.widgetWithText(TextField, 'Module name *'), 'Basics Module');
        await tester.tap(find.widgetWithText(TextButton, 'Add lesson'));
        await tester.pump(const Duration(milliseconds: 300));

        await tester.enterText(find.widgetWithText(TextField, 'Lesson title *'), 'Intro PDF Notes');
        await selectDropdown(tester, 'Type', 'PDF');

        fakePicker.queued.add([
          _FakePlatformFile('notes.pdf', utf8.encode('%PDF-1.4\nfake pdf content bytes for test\n%%EOF')),
        ]);
        await tapVis(tester, find.widgetWithText(OutlinedButton, 'Upload PDF document'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        final urlField = tester.widget<TextField>(
            find.widgetWithText(TextField, 'Media link (or upload above)'));
        expect(urlField.controller!.text, 'http://65.20.92.22:8000/local-uploads/qa-lesson.pdf');
        expect(fakePicker.requestedExts.last, contains('pdf'));

        // Add second lesson (audio via pasted URL + duration).
        await tester.tap(find.widgetWithText(TextButton, 'Add lesson'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(find.widgetWithText(TextField, 'Lesson title *').at(1), 'Audio lecture');
        await selectDropdownForIndex(tester, 'Type', 1, 'Audio');
        await tester.enterText(find.widgetWithText(TextField, 'Minutes').at(1), '12');
        await tester.enterText(
            find.widgetWithText(TextField, 'Media link (or upload above)').at(1),
            'https://media.example.com/lecture.mp3');
        await tester.pump(const Duration(milliseconds: 200));

        await tapVis(tester, find.widgetWithText(FilledButton, 'Create Course'));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pump(const Duration(milliseconds: 700));

        expect(createdBody, isNotNull);
        expect(createdBody!['language'], 'Punjabi');
        expect(createdBody!['thumbnailUrl'], 'https://img.example.com/cover.png');
        expect(createdBody!['accessType'], 'free');
        final mods = createdBody!['modules'] as List;
        expect(mods.length, 1);
        final m0 = mods[0] as Map;
        expect((m0['id'] as String).isNotEmpty, isTrue);
        expect(m0['title'], 'Basics Module');
        final lessons = m0['lessons'] as List;
        expect(lessons.length, 2);

        final l0 = lessons[0] as Map;
        expect(l0['kind'], 'pdf');
        expect(l0['title'], 'Intro PDF Notes');
        expect(l0['mediaUrl'], 'http://65.20.92.22:8000/local-uploads/qa-lesson.pdf');
        expect((l0['resources'] as List).first['downloadUrl'], 'http://65.20.92.22:8000/local-uploads/qa-lesson.pdf');
        expect((l0['id'] as String).isNotEmpty, isTrue);

        final l1 = lessons[1] as Map;
        expect(l1['kind'], 'audio');
        expect(l1['mediaUrl'], 'https://media.example.com/lecture.mp3');
        expect(l1['durationMinutes'], 12);

        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('blank module/lesson validation blocks POST and >5 MB file uploads with NO client-side cap',
        (tester) async {
      var createCalls = 0;
      var uploadCalls = 0;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/courses' && req.method == 'POST') {
          createCalls++;
          return jsonResp({'id': 'should-not-happen'}, 201);
        }
        if (req.url.path == '/v1/uploads') {
          uploadCalls++;
          expect(req.bodyBytes.length, greaterThan(5 * 1024 * 1024));
          return jsonResp([{'url': 'https://uploaded.example/huge.pdf'}], 200);
        }
        return jsonResp({'data': []}, 200);
      });

      await pumpWithMock(tester, sheetHost(), mock, act: () async {
        await tapVis(tester, find.text('Open sheet'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(find.widgetWithText(TextField, 'Course title *'), 'Soil Science 101');
        await tester.pump(const Duration(milliseconds: 150));

        // Module without a name.
        await tapVis(tester, find.text('Add Module').first);
        await tapVis(tester, find.widgetWithText(FilledButton, 'Create Course'));
        expect(find.textContaining('Enter a name for Module 1'), findsOneWidget);
        expect(createCalls, 0);

        await tester.enterText(find.widgetWithText(TextField, 'Module name *'), 'M1');
        await tester.tap(find.widgetWithText(TextButton, 'Add lesson'));
        await tester.pump(const Duration(milliseconds: 300));
        await tapVis(tester, find.widgetWithText(FilledButton, 'Create Course'));
        expect(find.textContaining('Enter lesson 1 title in Module 1'), findsOneWidget);

        await tester.enterText(find.widgetWithText(TextField, 'Lesson title *'), 'Lesson with missing link');
        await tapVis(tester, find.widgetWithText(FilledButton, 'Create Course'));
        expect(find.textContaining('Upload or paste a Video link'), findsOneWidget);
        expect(createCalls, 0);

        // Oversized PDF (>5 MB) is uploaded as-is — no client-side size cap.
        fakePicker.queued.add([
          _FakePlatformFile('huge.pdf', List<int>.filled(6 * 1024 * 1024, 65), reportedSize: 6 * 1024 * 1024),
        ]);
        await tapVis(tester, find.widgetWithText(OutlinedButton, 'Upload Video'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(uploadCalls, 1);
        expect(find.text('https://uploaded.example/huge.pdf'), findsOneWidget);
        expect(find.textContaining('5 MB'), findsNothing);
      });
    });
  });

  group('Course Builder Modules manager (real modules from GET /courses/{id})', () {
    testWidgets('reads modules not from curriculum, posts with id, PUTs lessons preserving existing, updates counts',
        (tester) async {
      final moduleStore = <Map<String, dynamic>>[
        {
          'id': 'm-1',
          'title': 'Module One',
          'description': '',
          'order': 1,
          'lessons': [
            {'id': 'l-1', 'title': 'Old Lesson', 'kind': 'video', 'durationMinutes': 10, 'order': 1},
          ],
        },
      ];
      String? postBody;
      String? putPath;
      String? putBody;
      var curriculumCalls = 0;

      Map<String, dynamic> courseJson() => {
            'id': 'crs-1',
            'title': 'Course With Modules',
            'status': 'published',
            'category': 'Agronomy',
            'language': 'en',
            'priceRupees': 0,
            'modules': moduleStore,
          };

      final mock = MockClient((req) async {
        if (req.method == 'GET' &&
            (req.url.path == '/v1/courses/mine' || req.url.path == '/v1/teachers/courses/mine')) {
          return jsonResp({'data': [courseJson()], 'total': 1}, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/courses/crs-1') {
          return jsonResp(courseJson(), 200);
        }
        if (req.url.path == '/v1/courses/crs-1/curriculum') {
          curriculumCalls++;
          return jsonResp({'syllabus': 'no modules here'}, 200);
        }
        if (req.method == 'POST' && req.url.path == '/v1/courses/crs-1/modules') {
          final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          if (body['id'] == null || (body['id'] as String).isEmpty) {
            return jsonResp({'error': {'code': 'VALIDATION_ERROR', 'message': 'id required'}}, 422);
          }
          postBody = req.body;
          moduleStore.add(body);
          return jsonResp(body, 201);
        }
        if (req.method == 'PUT' && req.url.path.startsWith('/v1/courses/crs-1/modules/')) {
          putPath = req.url.path;
          final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          putBody = req.body;
          final idx = moduleStore.indexWhere((m) => m['id'] == body['id']);
          if (idx >= 0) moduleStore[idx] = body;
          return jsonResp(body, 200);
        }
        return jsonResp({'error': {'code': 'X', 'message': 'unhandled ${req.url.path}'}}, 500);
      });

      await pumpWithMock(tester, const CourseBuilderPage(lang: 'en'), mock, act: () async {
        expect(find.textContaining('1 modules · 1 lessons'), findsOneWidget);

        await tapVis(tester, find.widgetWithText(OutlinedButton, 'Modules (1)'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Module One'), findsOneWidget);
        expect(find.text('Old Lesson'), findsOneWidget);
        expect(curriculumCalls, 0, reason: 'must read GET /courses/{id}, not /curriculum');

        // Add second module via bottom sheet Add Module FilledButton.
        await tapVis(tester, find.widgetWithText(FilledButton, 'Add Module'));
        await tester.pump(const Duration(milliseconds: 400));
        final dlgNameField = find.descendant(
            of: find.byType(AlertDialog), matching: find.widgetWithText(TextField, 'Module name *'));
        await tester.enterText(dlgNameField, 'Module Two');
        await tapVis(tester, find.widgetWithText(ElevatedButton, 'Save Module'));
        await tester.pump(const Duration(milliseconds: 600));

        expect(postBody, isNotNull);
        expect(find.text('Module Two'), findsOneWidget);
        expect(find.textContaining('Modules (2)'), findsWidgets);
        await hideSnack(tester);

        // Open first module via its Add lesson TextButton and append a video lesson.
        await tapVis(tester, find.widgetWithText(TextButton, 'Add lesson').first);
        await tester.pump(const Duration(milliseconds: 400));
        final dlg = find.byType(AlertDialog);
        final innerAddLesson = find.descendant(
            of: dlg, matching: find.widgetWithText(TextButton, 'Add lesson'));
        await tapVis(tester, innerAddLesson);
        await tester.pump(const Duration(milliseconds: 300));

        final titleFieldsInDlg = find.descendant(
            of: dlg, matching: find.widgetWithText(TextField, 'Lesson title *'));
        await tester.enterText(titleFieldsInDlg.last, 'Second Lesson');
        final urlFieldsInDlg = find.descendant(
            of: dlg, matching: find.widgetWithText(TextField, 'Media link (or upload above)'));
        await tester.enterText(urlFieldsInDlg.last, 'https://cdn.example.com/second.mp4');
        await tester.pump(const Duration(milliseconds: 200));

        await tapVis(tester, find.widgetWithText(ElevatedButton, 'Save Module'));
        await tester.pump(const Duration(milliseconds: 600));

        expect(putPath, '/v1/courses/crs-1/modules/m-1');
        final putMap = jsonDecode(putBody!) as Map;
        expect(putMap['id'], 'm-1');
        final lessons = putMap['lessons'] as List;
        expect(lessons.length, 2);
        expect(lessons[0]['title'], 'Old Lesson');
        expect(lessons[1]['title'], 'Second Lesson');
        expect(lessons[1]['kind'], 'video');
        expect(lessons[1]['mediaUrl'], 'https://cdn.example.com/second.mp4');
        expect(find.text('Second Lesson'), findsOneWidget);
        await hideSnack(tester);

        // Close sheet -> Course Builder reloads counts.
        await tapVis(tester, find.byTooltip('Close'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.textContaining('2 modules · 2 lessons'), findsOneWidget);
      });
    });
  });

  group('Questions Desk — StudentChatDeskPage 1:1 chat per student persona', () {
    testWidgets('dedupes per studentId, filters by name, opens stable room, aligns fromId & sends',
        (tester) async {
      Map<String, dynamic>? openChatBody;
      Map<String, dynamic>? sentBody;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/teachers/students') {
          return jsonResp({
            'data': [
              {
                'enrollmentId': 'e1',
                'studentId': 'st-1',
                'studentName': 'Ramesh Patil',
                'studentPhone': '+919811111111',
                'courseId': 'c1',
                'courseTitle': 'Tomato Farming',
              },
              {
                'enrollmentId': 'e2',
                'studentId': 'st-1',
                'studentName': 'Ramesh Patil',
                'studentPhone': '+919811111111',
                'courseId': 'c2',
                'courseTitle': 'Wheat Farming',
              },
              {
                'enrollmentId': 'e3',
                'studentId': 'st-2',
                'studentName': 'Sunita Kadam',
                'studentPhone': '+919822222222',
                'courseId': 'c1',
                'courseTitle': 'Tomato Farming',
              },
            ],
            'total': 3,
          }, 200);
        }
        if (req.url.path == '/v1/teachers/chat/rooms') {
          return jsonResp({'data': []}, 200);
        }
        if (req.url.path == '/v1/teachers/chat/open' && req.method == 'POST') {
          openChatBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          return jsonResp({'roomId': 'room-ramesh', 'studentId': 'st-1'}, 201);
        }
        if (req.url.path == '/v1/chat/rooms/room-ramesh/messages') {
          if (req.method == 'POST') {
            sentBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
            return jsonResp({
              'id': 'm3',
              'text': sentBody!['text'],
              'fromId': 'inst-1',
              'createdAt': '2026-12-21T10:05:00Z',
            }, 201);
          }
          return jsonResp({
            'data': [
              {
                'id': 'm1',
                'text': 'Doubt on NPK dose',
                'fromId': 'st-1',
                'fromName': 'Ramesh',
                'createdAt': '2026-12-21T10:00:00Z',
              },
              {
                'id': 'm2',
                'text': 'Apply 10 kg urea per acre',
                'fromId': 'inst-1',
                'fromName': 'Test Instructor',
                'createdAt': '2026-12-21T10:01:00Z',
              },
            ],
          }, 200);
        }
        if (req.url.path == '/v1/chat/rooms/room-ramesh/read') {
          return jsonResp({'ok': true}, 200);
        }
        return jsonResp({'data': []}, 200);
      });

      await pumpWithMock(tester, const StudentChatDeskPage(lang: 'en'), mock, act: () async {
        // Deduplicated by studentId: 3 rows -> 2 students, Ramesh once.
        expect(find.text('Students (2)'), findsOneWidget);
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('Sunita Kadam'), findsOneWidget);

        // Filter by student name.
        await tester.enterText(find.widgetWithText(TextField, 'Filter by student name'), 'sunita');
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Sunita Kadam'), findsOneWidget);
        expect(find.text('Ramesh Patil'), findsNothing);

        await tester.enterText(find.widgetWithText(TextField, 'Filter by student name'), 'ramesh');
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Ramesh Patil'), findsOneWidget);
        expect(find.text('Sunita Kadam'), findsNothing);

        // Open Ramesh's 1:1 chat window.
        await tester.tap(find.text('Ramesh Patil'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(openChatBody, {'studentId': 'st-1'});
        expect(find.byType(ChatThreadPage), findsOneWidget);
        expect(find.text('Doubt on NPK dose'), findsOneWidget);
        expect(find.text('Apply 10 kg urea per acre'), findsOneWidget);
        expect(find.text('Ramesh'), findsWidgets, reason: 'fromName shown on peer bubble');

        final peerBubble = tester.widget<Align>(
          find.ancestor(of: find.text('Doubt on NPK dose'), matching: find.byType(Align)).first,
        );
        final myBubble = tester.widget<Align>(
          find.ancestor(of: find.text('Apply 10 kg urea per acre'), matching: find.byType(Align)).first,
        );
        expect(peerBubble.alignment, Alignment.centerLeft);
        expect(myBubble.alignment, Alignment.centerRight,
            reason: 'fromId == my user id aligns instructor message to the right');

        // Send a reply back.
        await tester.enterText(
            find.widgetWithText(TextField, 'Type a message…'), 'Namaste from instructor');
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(sentBody, {'text': 'Namaste from instructor'});
        expect(find.text('Namaste from instructor'), findsOneWidget);
        Navigator.of(tester.element(find.byType(ChatThreadPage))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      });
    });
  });

  group('InstructorCertificatesPage — Option 2 full lifecycle', () {
    testWidgets('create -> Pending locks PDF/WhatsApp/Email -> View preview -> server admin tag unlocks real PDF + shares -> Revoke reason',
        (tester) async {
      final tmpDir = Directory.systemTemp.createTempSync('instructor_cert_test_');
      addTearDown(() {
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      });

      var saveFileCalls = 0;
      List<int>? capturedPdfBytes;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => tmpDir.path,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('flutter_file_dialog'),
        (call) async {
          if (call.method == 'saveFile') {
            saveFileCalls++;
            final args = Map<String, dynamic>.from(call.arguments as Map);
            final src = File(args['sourceFilePath'] as String);
            if (src.existsSync()) capturedPdfBytes = src.readAsBytesSync();
            return 'content://downloads/cert_saved.pdf';
          }
          return null;
        },
      );
      addTearDown(() {
        messenger.setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
        messenger.setMockMethodCallHandler(
            const MethodChannel('flutter_file_dialog'), null);
      });

      var revoked = false;
      var serverAdminFlag = false;
      Map<String, dynamic>? issueBody;
      Map<String, dynamic>? revokeBody;
      var issueCalls = 0;

      final studentRow = <String, dynamic>{
        'enrollmentId': 'e1',
        'studentId': 'st-1',
        'studentName': 'Sonali Kathe',
        'studentPhone': '+919876543210',
        'courseId': 'crs-1',
        'courseTitle': 'Dairy Farming Basics',
        'progressPercent': 100.0,
        'isCompleted': true,
        'certificateId': null,
        'accessStatus': 'granted',
      };
      final incompleteRow = <String, dynamic>{
        'enrollmentId': 'e2',
        'studentId': 'st-2',
        'studentName': 'Incomplete Learner',
        'courseId': 'crs-1',
        'courseTitle': 'Dairy Farming Basics',
        'progressPercent': 40.0,
        'isCompleted': false,
        'certificateId': null,
        'accessStatus': 'granted',
      };

      Map<String, dynamic> verifyJson() => {
            'isValid': !revoked,
            'certificateId': 'CERT-1',
            'recipientName': 'Sonali Kathe',
            'courseTitle': 'Dairy Farming Basics',
            'issuedAt': '2026-12-21T06:34:28Z',
            'credential': null,
            'revoked': revoked ? {'by': 'inst-1', 'reason': revokeBody?['reason'] ?? 'QA'} : null,
            if (serverAdminFlag) 'adminVerified': true,
          };

      final mock = MockClient((req) async {
        if (req.url.path == '/v1/teachers/courses/mine') {
          return jsonResp({
            'data': [
              {'id': 'crs-1', 'title': 'Dairy Farming Basics', 'status': 'published'},
            ],
          }, 200);
        }
        if (req.url.path == '/v1/teachers/students') {
          return jsonResp({'data': [studentRow, incompleteRow]}, 200);
        }
        if (req.url.path == '/v1/teachers/courses/crs-1/students/st-1/certificate' &&
            req.method == 'POST') {
          issueCalls++;
          issueBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          studentRow['certificateId'] = 'CERT-1';
          studentRow['progressPercent'] = 100.0;
          studentRow['isCompleted'] = true;
          studentRow['learningStatus'] = 'completed';
          return jsonResp({'success': true, 'certificateId': 'CERT-1'}, 200);
        }
        if (req.url.path == '/v1/teachers/certificates/CERT-1/verify' ||
            req.url.path == '/v1/teachers/certificates/verify/CERT-1') {
          return jsonResp(verifyJson(), 200);
        }
        if (req.url.path == '/v1/teachers/certificates/CERT-1/download') {
          return jsonResp({
            'certificateId': 'CERT-1',
            'recipientName': 'Sonali Kathe',
            'courseTitle': 'Dairy Farming Basics',
            'instructorName': 'Dev instructor',
            'issuedAt': '2026-12-21T06:34:28Z',
            'institution': 'GyanSetu Digital Krishi Gurukul',
            'platform': 'Agrovercity',
            'certificateTitle': 'Certificate of Completion in Dairy Farming Basics',
            'fingerprintSha256': sha,
            'verificationUrl': 'https://agrovercity.com/verify/cert/CERT-1',
            'qrPayload': '{"v":"https://agrovercity.com/verify/cert/CERT-1"}',
            'note': 'Tamper-evident certificate',
          }, 200);
        }
        if (req.url.path == '/v1/teachers/certificates/CERT-1/revoke' && req.method == 'POST') {
          revokeBody = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          revoked = true;
          return jsonResp({'success': true}, 200);
        }
        if (req.url.path == '/v1/courses/crs-1/certificate') {
          return jsonResp({
            'certificateId': 'CERT-1',
            'courseTitle': 'Dairy Farming Basics',
            'studentName': 'Sonali Kathe',
            'instructorName': 'Dev instructor',
            'institution': 'GyanSetu Digital Krishi Gurukul',
            'verificationUrl': 'https://agrovercity.com/verify/cert/CERT-1',
          }, 200);
        }
        return jsonResp({'data': []}, 200);
      });

      await pumpWithMock(tester, const InstructorCertificatesPage(lang: 'en'), mock, act: () async {
        expect(find.text('Issued Certificates (0)'), findsOneWidget);

        // Select Course then Student; ONLY completed students are listed.
        await selectDropdown(tester, 'Course *', 'Dairy Farming Basics');
        await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Student *'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Incomplete Learner (40%)'), findsNothing);
        expect(find.text('Sonali Kathe (100%)'), findsOneWidget);
        await tester.tap(find.text('Sonali Kathe (100%)').last);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Sonali Kathe'), findsWidgets);
        expect(find.text('Completed (100%)'), findsWidgets);

        await tester.enterText(find.widgetWithText(TextField, 'Notes (optional)'), 'Excellent progress');
        await tester.pump(const Duration(milliseconds: 150));
        await tapVis(tester, find.widgetWithText(FilledButton, 'Create Certificate'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        expect(issueCalls, 1);
        expect(issueBody, isNotNull);
        expect((issueBody!['customNote'] as String), contains('Excellent progress'));
        expect((issueBody!['customNote'] as String), contains('Certificate date:'));

        // Pending admin verification: chip visible, cert id & details shown, share/download locked.
        expect(find.text('Issued Certificates (1)'), findsOneWidget);
        expect(find.text('Pending admin verification'), findsWidgets);
        expect(find.text('Completed (100%)'), findsWidgets);
        expect(find.text('CERT-1'), findsWidgets);
        expect(find.byIcon(Icons.lock_rounded), findsWidgets);
        await hideSnack(tester);

        // Locked PDF download: no saveFile dialog call.
        await tapVis(tester, find.widgetWithText(OutlinedButton, 'Download PDF'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(saveFileCalls, 0);
        expect(find.textContaining('PDF download is locked'), findsWidgets);
        await hideSnack(tester);

        // Locked WhatsApp: no launchUrl call.
        await tapVis(tester, find.widgetWithText(OutlinedButton, 'WhatsApp'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(fakeLauncher.launched, isEmpty);
        expect(find.textContaining('WhatsApp sharing is locked'), findsWidgets);
        await hideSnack(tester);

        // Locked Email: no launchUrl call.
        await tapVis(tester, find.widgetWithText(OutlinedButton, 'Email'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(fakeLauncher.launched, isEmpty);
        expect(find.textContaining('Email sharing is locked'), findsWidgets);
        await hideSnack(tester);

        // On-screen Preview works while Pending and renders all logo Image widgets + signatures.
        await tapVis(tester, find.widgetWithText(OutlinedButton, 'View'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(CertificatePreviewPage), findsOneWidget);
        expect(find.text('Team Agrovercity'), findsWidgets);
        expect(find.byType(Image).evaluate().length, greaterThanOrEqualTo(4));
        Navigator.of(tester.element(find.byType(CertificatePreviewPage))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(InstructorCertificatesPage), findsOneWidget);

        // Simulate server returning real admin Verified flag -> refresh -> unlocks.
        serverAdminFlag = true;
        await tapVis(tester, find.byTooltip('Refresh'));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Admin Verified'), findsWidgets);
        expect(find.byIcon(Icons.lock_rounded), findsNothing);

        // Download PDF -> real bytes saved via native Save dialog, validated by poppler.
        final dlBtn = find.widgetWithText(OutlinedButton, 'Download PDF');
        await tester.ensureVisible(dlBtn);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(dlBtn);
          await Future<void>.delayed(const Duration(milliseconds: 1500));
        });
        await tester.pumpAndSettle();
        expect(saveFileCalls, 1);
        expect(capturedPdfBytes, isNotNull);
        expect(String.fromCharCodes(capturedPdfBytes!.take(8)), '%PDF-1.4');
        final savedCopy = File('${tmpDir.path}/captured.pdf');
        savedCopy.writeAsBytesSync(capturedPdfBytes!, flush: true);
        final txt = Process.runSync('pdftotext', [savedCopy.path, '-']);
        expect(txt.exitCode, 0);
        for (final expected in [
          'Sonali Kathe',
          'Dairy Farming Basics',
          'CERT-1',
          'Team Agrovercity',
          'Dev instructor',
          '21 December 2026',
          'GyanSetu Digital Krishi Gurukul',
          sha,
        ]) {
          expect((txt.stdout as String), contains(expected), reason: expected);
        }
        expect(find.textContaining('PDF downloaded:'), findsWidgets);
        await hideSnack(tester);

        // WhatsApp share opens wa.me with normalized phone + encoded message.
        await tapVis(tester, find.widgetWithText(OutlinedButton, 'WhatsApp'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(find.widgetWithText(TextField, 'WhatsApp number *'), '9876501234');
        await tapVis(tester, find.widgetWithText(ElevatedButton, 'Share via WhatsApp'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(fakeLauncher.launched, isNotEmpty);
        final waUri = Uri.parse(fakeLauncher.launched.last);
        expect(waUri.host, 'wa.me');
        expect(waUri.path, '/919876501234');
        expect(waUri.queryParameters['text'], contains('Sonali Kathe'));
        expect(waUri.queryParameters['text'], contains('CERT-1'));
        await hideSnack(tester);

        // Email share opens mailto with encoded subject/body.
        await tapVis(tester, find.widgetWithText(OutlinedButton, 'Email'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(find.widgetWithText(TextField, 'Email address *'), 'buyer@example.com');
        await tapVis(tester, find.widgetWithText(ElevatedButton, 'Share via Email'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        final mailUri = Uri.parse(fakeLauncher.launched.last);
        expect(mailUri.scheme, 'mailto');
        expect(mailUri.path, 'buyer@example.com');
        expect(mailUri.queryParameters['subject'], contains('CERT-1'));
        expect(mailUri.queryParameters['body'], contains('Sonali Kathe'));
        await hideSnack(tester);

        // Revoke requires reason (3..500 chars) and sends {reason} in POST body.
        await tapVis(tester, find.widgetWithText(TextButton, 'Revoke'));
        await tester.pump(const Duration(milliseconds: 400));
        await tapVis(tester, find.widgetWithText(ElevatedButton, 'Revoke'));
        expect(find.textContaining('at least 3 characters'), findsOneWidget);
        expect(revokeBody, isNull);

        await tester.enterText(find.widgetWithText(TextField, 'Reason *'), 'Course cancelled by admin QA');
        await tapVis(tester, find.widgetWithText(ElevatedButton, 'Revoke'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 600));
        expect(revokeBody, {'reason': 'Course cancelled by admin QA'});
        expect(find.text('Revoked / Invalid'), findsWidgets);
        expect(find.byIcon(Icons.lock_rounded), findsWidgets);
      });
    });
  });

  testWidgets('router drops Live Sessions / Batches / Assignments and routes Questions Desk to chat',
      (tester) async {
    late BuildContext ctx;
    final mock = MockClient((req) async => jsonResp({'data': []}, 200));
    await pumpWithMock(
      tester,
      Scaffold(
        body: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.shrink();
          },
        ),
      ),
      mock,
      act: () async {
        expect(openInstructorFeature(ctx, 'Live Sessions'), isFalse);
        expect(openInstructorFeature(ctx, 'Batches'), isFalse);
        expect(openInstructorFeature(ctx, 'Assignments'), isFalse);
        expect(openInstructorFeature(ctx, 'Questions Desk', lang: 'en'), isTrue);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(StudentChatDeskPage), findsOneWidget);
      },
    );
  });
}

Future<void> selectDropdownForIndex(
  WidgetTester tester,
  String label,
  int index,
  String itemText,
) async {
  final dd = find.widgetWithText(DropdownButtonFormField<String>, label).at(index);
  await tester.ensureVisible(dd);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(dd);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.tap(find.text(itemText).last);
  await tester.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 4 && find.byType(DropdownMenuItem).evaluate().isNotEmpty; i++) {
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 250));
  }
}
