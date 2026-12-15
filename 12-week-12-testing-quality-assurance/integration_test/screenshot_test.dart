import 'package:campus_notify/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Alur yang sama dengan [app_test.dart], tapi dengan screenshot di setiap
/// tahap. Dijalankan dengan `flutter drive` (butuh test_driver/integration_test.dart).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<bool> waitFor(
    WidgetTester tester,
    Finder finder, {
    int maxMs = 20000,
  }) async {
    for (var waited = 0; waited < maxMs; waited += 200) {
      await tester.pump(const Duration(milliseconds: 200));
      if (finder.evaluate().isNotEmpty) return true;
    }
    return false;
  }

  Future<void> tapLoginWhenEnabled(WidgetTester tester) async {
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      final finder = find.byKey(const Key('login-button'));
      if (finder.evaluate().isEmpty) continue;
      if (tester.widget<FilledButton>(finder).onPressed != null) {
        await tester.tap(finder);
        await tester.pump(const Duration(milliseconds: 300));
        return;
      }
    }
  }

  testWidgets('alur utama + screenshot', (tester) async {
    app.main();
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();

    final diLogin = await waitFor(tester, find.byKey(const Key('login-button')));
    if (diLogin) {
      await binding.takeScreenshot('12-01-login');
      await tapLoginWhenEnabled(tester);
    }

    expect(
      await waitFor(tester, find.byKey(const Key('home-list')), maxMs: 30000),
      isTrue,
    );
    await tester.pumpAndSettle();
    await binding.takeScreenshot('12-02-home');

    await tester.tap(find.byKey(const Key('search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('search-field')), 'beasiswa');
    await waitFor(tester, find.byKey(const Key('search-result-7')), maxMs: 10000);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('12-03-search');

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('logout-button')));
    await waitFor(tester, find.byKey(const Key('login-button')), maxMs: 10000);
    await tester.pumpAndSettle();
    await binding.takeScreenshot('12-04-logout');
  });
}
