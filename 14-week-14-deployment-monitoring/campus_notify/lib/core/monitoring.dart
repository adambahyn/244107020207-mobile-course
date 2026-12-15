import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Monitoring produksi: crash -> Crashlytics, event non-sensitif -> Analytics.
///
/// Aturan: TIDAK pernah mengirim NIM, email, nomor HP, isi pengumuman, atau
/// token ke Analytics. Hanya nama event dan parameter non-pribadi.
class Monitoring {
  const Monitoring._();

  static final analytics = FirebaseAnalytics.instance;
  static final crashlytics = FirebaseCrashlytics.instance;

  /// Pasang penangkap error global (Flutter + isolate).
  static void install() {
    final prior = FlutterError.onError;
    FlutterError.onError = (details) {
      prior?.call(details);
      crashlytics.recordFlutterFatalError(details);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: false);
      return true;
    };
  }

  /// Event yang aman: nama statis + nilai teknis.
  static Future<void> logEvent(
    String name, [
    Map<String, Object> params = const {},
  ]) async {
    try {
      await analytics.logEvent(name: name, parameters: params);
    } on Object catch (e) {
      // Monitoring tidak boleh menjatuhkan aplikasi (dan harus aman di
      // unit test tanpa Firebase App).
      try {
        await crashlytics.recordError(
          e,
          StackTrace.current,
          reason: 'analytics_failed',
          fatal: false,
        );
      } on Object {
        // Firebase belum siap / tidak ada App: abaikan.
      }
    }
  }

  /// Error non-fatal dari lapisan domain/data.
  static Future<void> logError(
    Object error,
    StackTrace stack, {
    required String context,
  }) async {
    await crashlytics.recordError(error, stack, reason: context, fatal: false);
  }
}
