import 'package:flutter_test/flutter_test.dart';
import 'package:agrovercity_mobile/main.dart';

void main() {
  testWidgets('App renders login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const AgrovercityApp());
    expect(find.text('AGROVERCITY'), findsOneWidget);
    expect(find.text('Whatsapp Number'), findsOneWidget);
    expect(find.text('MPIN'), findsOneWidget);
    expect(find.text('Secure Login'), findsOneWidget);
  });
}
