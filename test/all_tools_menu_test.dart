import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agrovercity_mobile/models/menu_tool_item.dart';
import 'package:agrovercity_mobile/screens/menu_screen.dart';
import 'package:agrovercity_mobile/widgets/agrovercity_menu_sheet.dart';

/// All Tools menu (2026-12-18 user decision):
/// 1. Tiles appear in the user-mandated order (AI Analysis → … → Climate & Water).
/// 2. Each card shows ONLY the label in the selected language (no fixed
///    Marathi + English pair), matching the ecosystem pages' own titles.
void main() {
  /// Expected tile order per language (docs/13 + user list 2026-12-18).
  const enOrder = [
    'AI Analysis',
    'AI Crop Scanner',
    'My Diary',
    'Profit & Loss',
    'Government Schemes',
    'My Land Records (7/12)',
    'Agriculture News & Audio',
    'Ads & Promotions',
    'Invite & Earn',
    'Coins & Rewards',
    'Courses',
    'Agri Market',
    'Climate & Water',
  ];
  const hiOrder = [
    'AI विश्लेषण',
    'AI फसल स्कैनर',
    'मेरी डायरी',
    'नफा और हानि',
    'सरकारी योजनाएं',
    'मेरे भूमि रिकॉर्ड (7/12)',
    'कृषि समाचार और ऑडियो',
    'विज्ञापन और प्रचार',
    'आमंत्रित करें और कमाएं',
    'कॉइन्स और रिवॉर्ड',
    'कोर्स',
    'एग्री मार्केट',
    'जलवायु और जल',
  ];
  const mrOrder = [
    'AI विश्लेषण',
    'AI पीक स्कॅनर',
    'माझी डायरी',
    'नफा व तोटा',
    'शासकीय योजना',
    'माझे जमीन अभिलेख (7/12)',
    'कृषी बातम्या व ऑडिओ',
    'जाहिराती व प्रचार',
    'आमंत्रित करा व कमवा',
    'कॉइन्स व रिवॉर्ड',
    'कोर्स',
    'ॲग्री मार्केट',
    'हवामान व पाणी',
  ];

  Future<void> pumpSheet(WidgetTester tester, String lang) async {
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AgrovercityMenuSheet(lang: lang, onClose: () {}),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Grid order (row-major) of the given titles on screen.
  List<String> onScreenOrder(WidgetTester tester, List<String> titles) {
    final placed = <({String title, double x, double y})>[];
    for (final t in titles) {
      final finder = find.text(t);
      expect(finder, findsOneWidget, reason: 'tile label "$t" should render exactly once');
      final center = tester.getCenter(finder);
      placed.add((title: t, x: center.dx, y: center.dy));
    }
    // Bucket into rows (tolerance 14px), sort rows by y, tiles by x.
    placed.sort((a, b) => a.y.compareTo(b.y));
    final rows = <List<({String title, double x, double y})>>[];
    for (final p in placed) {
      if (rows.isEmpty || (p.y - rows.last.last.y).abs() > 14) {
        rows.add([p]);
      } else {
        rows.last.add(p);
      }
    }
    final order = <String>[];
    for (final row in rows) {
      row.sort((a, b) => a.x.compareTo(b.x));
      order.addAll(row.map((e) => e.title));
    }
    return order;
  }

  test('allTools has exactly the 13 user-mandated tiles in order (ids)', () {
    expect(MenuToolItem.allTools.map((t) => t.id).toList(), [
      'ai_analytics',
      'ai_scanner',
      'diary',
      'profit_loss',
      'govt_schemes',
      'satbara_land',
      'news_audio',
      'advertisement',
      'refer_earn',
      'kisan_coins',
      'courses',
      'shopping_mall',
      'climate_water',
    ]);
  });

  testWidgets('English sheet: tiles in user order, English labels only',
      (tester) async {
    await pumpSheet(tester, 'en');
    expect(onScreenOrder(tester, enOrder), enOrder);
    // No other-language labels leak in.
    for (final t in hiOrder.followedBy(mrOrder)) {
      // 'AI विश्लेषण' appears in both hi and mr — still must be absent in en.
      expect(find.text(t), findsNothing,
          reason: 'non-English label "$t" must not render on the en sheet');
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Hindi sheet: tiles in user order, Hindi labels only',
      (tester) async {
    await pumpSheet(tester, 'hi');
    expect(onScreenOrder(tester, hiOrder), hiOrder);
    expect(find.text('AI Analysis'), findsNothing);
    expect(find.text('Government Schemes'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Marathi sheet: tiles in user order, Marathi labels only',
      (tester) async {
    await pumpSheet(tester, 'mr');
    expect(onScreenOrder(tester, mrOrder), mrOrder);
    expect(find.text('AI Analysis'), findsNothing);
    expect(find.text('Climate & Water'), findsNothing);
    // Climate tile's Marathi slot must be real Marathi, not the old
    // English-text-in-Marathi-field bug.
    expect(find.text('हवामान व पाणी'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('MenuScreen language toggle actually relabels the sheet',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'agrovercity_language': 'mr',
    });
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MenuScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // Saved language is mr → Marathi tile labels.
    expect(find.text('AI पीक स्कॅनर'), findsOneWidget);
    expect(find.text('AI Crop Scanner'), findsNothing);
    // Toggle mr → hi.
    await tester.tap(find.text('language'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('AI फसल स्कैनर'), findsOneWidget);
    expect(find.text('AI पीक स्कॅनर'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
