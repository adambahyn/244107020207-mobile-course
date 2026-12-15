import 'package:campus_notify/features/auth/data/datasources/token_store.dart';

/// Fake in-memory: menggantikan Keystore/Keychain supaya unit test tidak
/// menyentuh platform channel.
class FakeTokenStore implements TokenStore {
  String? access;
  String? refresh;
  int clears = 0;

  @override
  Future<void> save({required String access, required String refresh}) async {
    this.access = access;
    this.refresh = refresh;
  }

  @override
  Future<String?> readAccess() async => access;

  @override
  Future<String?> readRefresh() async => refresh;

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
    clears++;
  }
}
