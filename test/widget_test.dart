import 'package:flutter_test/flutter_test.dart';
import 'package:hadirgo/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const HadirGoApp());

    // Karena halaman pertama adalah SplashScreen, kita cek apakah HadirGo muncul
    expect(find.text('HadirGo'), findsOneWidget);
  });
}