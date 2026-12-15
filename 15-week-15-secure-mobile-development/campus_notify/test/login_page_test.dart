import 'package:campus_notify/features/auth/presentation/pages/login_page.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_token_store.dart';

/// Widget test halaman login dengan fake token store (tanpa Keystore).
Widget _app(FakeTokenStore store) => ProviderScope(
  overrides: [tokenStoreProvider.overrideWithValue(store)],
  child: const MaterialApp(home: LoginPage()),
);

void main() {
  testWidgets('tampilan awal: field kosong error belum ada', (tester) async {
    await tester.pumpWidget(_app(FakeTokenStore()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('email-field')), findsOneWidget);
    expect(find.byKey(const Key('password-field')), findsOneWidget);
    expect(find.byKey(const Key('login-button')), findsOneWidget);
    expect(find.byKey(const Key('login-error')), findsNothing);
  });

  testWidgets('kata sandi pendek menampilkan pesan error', (tester) async {
    final store = FakeTokenStore();
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('password-field')), '123');
    await tester.tap(find.byKey(const Key('login-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-error')), findsOneWidget);
    expect(find.text('Email atau kata sandi tidak valid'), findsOneWidget);
    expect(store.access, isNull);
  });

  testWidgets('kredensial valid menyimpan sesi tanpa pesan error', (
    tester,
  ) async {
    final store = FakeTokenStore();
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();

    // Field login sengaja dikosongkan di build rilis (F6: tidak ada
    // kredensial demo yang tertanam di binary), jadi diisini lewat input test.
    await tester.enterText(
      find.byKey(const Key('email-field')),
      'mahasiswa@polinema.ac.id',
    );
    await tester.enterText(find.byKey(const Key('password-field')), 'rahasia123');
    await tester.tap(find.byKey(const Key('login-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-error')), findsNothing);
    expect(store.access, 'mock-access-for-mahasiswa@polinema.ac.id');
  });
}
