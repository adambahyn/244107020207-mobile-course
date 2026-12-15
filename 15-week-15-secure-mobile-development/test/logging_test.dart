import 'package:campus_notify/core/logging.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('redact', () {
    test('menyembunyikan bearer token', () {
      expect(
        redact('Authorization: Bearer abc.def-123_x'),
        'Authorization: Bearer [REDACTED]',
      );
    });

    test('menyembunyikan api key dan password', () {
      expect(redact('api_key=sk-abcdef123456'), contains('[REDACTED]'));
      expect(redact('password: "rahasia123"'), contains('[REDACTED]'));
      expect(redact('token=eyJhbGciOi'), contains('[REDACTED]'));
    });

    test('menyembunyikan nomor HP dan email', () {
      expect(redact('no hp 0812-3456-7890'), 'no hp [REDACTED-NO-HP]');
      expect(
        redact('email mahasiswa@polinema.ac.id'),
        'email [REDACTED-EMAIL]',
      );
    });

    test('pesan biasa tetap utuh', () {
      expect(redact('pengumuman dimuat'), 'pengumuman dimuat');
    });
  });
}
