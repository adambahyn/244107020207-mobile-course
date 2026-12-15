import 'package:campus_notify/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Pumps sampai [finder] muncul atau waktu (waktu palsu) habis.
Future<bool> _waitFor(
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

/// Teks yang sedang tampil, untuk pesan kegagalan yang informatif.
List<String> _visibleTexts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data)
    .whereType<String>()
    .toList();

/// Tombol login nonaktif selama [authStateProvider] masih memuat sesi.
/// Tunggu tombol aktif baru diklik.
Future<void> _tapLoginWhenEnabled(WidgetTester tester) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    final finder = find.byKey(const Key('login-button'));
    if (finder.evaluate().isEmpty) continue;
    final button = tester.widget<FilledButton>(finder);
    if (button.onPressed != null) {
      await tester.tap(finder);
      await tester.pump(const Duration(milliseconds: 300));
      return;
    }
  }
}

/// Alur utama di perangkat fisik: login -> beranda -> pencarian -> logout.
///
/// Jalankan: `flutter test integration_test/app_test.dart -d DEVICE_ID`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login lalu daftar pengumuman tampil', (tester) async {
    app.main();

    // Sesi lama (token tersimpan) langsung masuk beranda; login hanya bila perlu.
    final diLogin = await _waitFor(tester, find.byKey(const Key('login-button')));
    if (diLogin) {
      await _tapLoginWhenEnabled(tester);
    }

    final adaBeranda = await _waitFor(
      tester,
      find.byKey(const Key('home-list')),
      maxMs: 30000,
    );
    expect(
      adaBeranda,
      isTrue,
      reason:
          'Beranda tidak muncul. Teks yang tampil: ${_visibleTexts(tester)}',
    );
    expect(find.byKey(const ValueKey('tile-3')), findsOneWidget);

    // Cari pengumuman judul "beasiswa".
    await tester.tap(find.byKey(const Key('search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('search-field')), 'beasiswa');
    final adaHasil = await _waitFor(
      tester,
      find.byKey(const Key('search-result-7')),
      maxMs: 10000,
    );
    expect(
      adaHasil,
      isTrue,
      reason: 'Hasil pencarian tidak muncul. Teks: ${_visibleTexts(tester)}',
    );

    // Kembali ke beranda lalu logout -> halaman login.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('logout-button')));
    final adaLogin = await _waitFor(
      tester,
      find.byKey(const Key('login-button')),
      maxMs: 10000,
    );
    expect(adaLogin, isTrue, reason: 'Logout tidak kembali ke halaman login.');
  });
}
