import 'package:campus_notify/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Alur utama di perangkat fisik: login -> beranda menampilkan pengumuman.
/// Dijalankan dengan `flutter test integration_test/app_test.dart -d DEVICE`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login lalu daftar pengumuman tampil', (tester) async {
    app.main();
    await tester.pumpAndSettle();

    // Sesi lama (token tersimpan) langsung masuk beranda; login hanya jika perlu.
    if (find.byKey(const Key('login-button')).evaluate().isNotEmpty) {
      // Build rilis tidak lagi menyemayamkan kredensial demo (F6),
      // jadi field login diisi eksplisit oleh test.
      await tester.enterText(
        find.byKey(const Key('email-field')),
        'mahasiswa@polinema.ac.id',
      );
      await tester.enterText(find.byKey(const Key('password-field')), 'rahasia123');
      await tester.tap(find.byKey(const Key('login-button')));
      await tester.pumpAndSettle();
    }

    expect(find.byKey(const Key('home-list')), findsOneWidget);
    expect(find.byKey(const ValueKey('tile-3')), findsOneWidget);

    // Buka pencarian lewat app bar dan saring judul.
    await tester.tap(find.byKey(const Key('search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('search-field')), 'beasiswa');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-result-7')), findsOneWidget);

    // Kembali ke beranda lalu logout -> kembali ke halaman login.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('logout-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-button')), findsOneWidget);
  });
}
