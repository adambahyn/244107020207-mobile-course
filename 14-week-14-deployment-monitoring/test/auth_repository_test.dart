import 'package:campus_notify/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_token_store.dart';

/// Unit test aturan login + siklus token, tanpa Flutter/Dio/Keystore.
void main() {
  late FakeTokenStore store;
  late AuthRepositoryImpl repo;

  setUp(() {
    store = FakeTokenStore();
    repo = AuthRepositoryImpl(store, latency: Duration.zero);
  });

  group('AuthRepositoryImpl.login', () {
    test('kredensial valid menyimpan token ke store', () async {
      final result = await repo.login(
        email: 'mahasiswa@polinema.ac.id',
        password: 'rahasia123',
      );

      expect(result.failure, isNull);
      expect(
        result.session?.access,
        'mock-access-for-mahasiswa@polinema.ac.id',
      );
      expect(store.access, result.session?.access);
      expect(store.refresh, result.session?.refresh);
      expect(await repo.hasSession(), isTrue);
    });

    test('email tanpa @ ditolak dan tidak menulis token', () async {
      final result = await repo.login(
        email: 'mahasiswa.polinema.ac.id',
        password: 'rahasia123',
      );

      expect(result.failure, isNotNull);
      expect(result.session, isNull);
      expect(store.access, isNull);
      expect(await repo.hasSession(), isFalse);
    });

    test('kata sandi 5 karakter ditolak (batas bawah 6)', () async {
      final result = await repo.login(
        email: 'mahasiswa@polinema.ac.id',
        password: '12345',
      );

      expect(result.failure?.message, 'Email atau kata sandi tidak valid');
      expect(store.access, isNull);
    });
  });

  group('AuthRepositoryImpl.refresh & logout', () {
    test('refresh token kosong gagal', () async {
      final result = await repo.refresh('');

      expect(result.access, isNull);
      expect(result.failure, isNotNull);
    });

    test('refresh token valid mengembalikan access baru', () async {
      final result = await repo.refresh('mock-refresh');

      expect(result.failure, isNull);
      expect(result.access, startsWith('mock-access-renewed-'));
    });

    test('logout menghapus access dan refresh', () async {
      await repo.login(
        email: 'mahasiswa@polinema.ac.id',
        password: 'rahasia123',
      );
      await repo.logout();

      expect(store.access, isNull);
      expect(store.refresh, isNull);
      expect(store.clears, 1);
      expect(await repo.accessToken(), isNull);
      expect(await repo.hasSession(), isFalse);
    });
  });
}
