import 'dart:developer' as dev;

import 'package:flutter/foundation.dart';

/// Pola yang tidak boleh bocor ke log perangkat.
final List<MapEntry<RegExp, String Function(Match)>> _rules = [
  MapEntry(
    RegExp(r'(Bearer\s+)[A-Za-z0-9\-._~+/=]+', caseSensitive: false),
    (m) => '${m[1]}[REDACTED]',
  ),
  MapEntry(
    RegExp(
      r'((?:access[_-]?token|refresh[_-]?token|api[_-]?key|apikey|token|password|secret)"?\s*[:=]\s*"?)[^"\s,}]+',
      caseSensitive: false,
    ),
    (m) => '${m[1]}[REDACTED]',
  ),
  MapEntry(
    RegExp(r'\b\d{3,4}[- ]?\d{3,4}[- ]?\d{3,4}\b'),
    (m) => '[REDACTED-NO-HP]',
  ),
  MapEntry(RegExp(r'[\w.+-]+@[\w-]+\.[\w.]{2,}'), (m) => '[REDACTED-EMAIL]'),
];

/// Mengubah data sensitif menjadi placeholder sebelum masuk log.
String redact(String message) {
  var out = message;
  for (final r in _rules) {
    out = out.replaceAllMapped(r.key, r.value);
  }
  return out;
}

/// Log aman: hanya aktif pada build debug, isi pesan sudah disanitasi.
/// Build release tidak mencatat apa pun ke logcat (verifikasi: `adb logcat -s
/// flutter:D app`).
void safeLog(String message, {String name = 'app', Object? error}) {
  if (!kDebugMode) return;
  dev.log(redact(message), name: name, error: error);
}
