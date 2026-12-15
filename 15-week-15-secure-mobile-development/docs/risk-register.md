# Risk Register — campus_notify (Minggu 15)

Risiko sisa setelah hardening Minggu 15. Skala: `likelihood` × `impact` →
Rendah / Sedang / Tinggi. Keputusan: **diterima** (dengan justifikasi),
**ditunda** (butuh prasyarat eksternal), atau **ditutup** (sudah diperbaiki &
diverifikasi).

| ID | Risiko | OWASP | L | I | Status | Keputusan & justifikasi | Verifikasi |
|---|---|---|---|---|---|---|---|
| R1 | Token & API key terbaca dari penyimpanan biasa | M9 | Rendah | Tinggi | Ditutup | Sudah di `flutter_secure_storage` dengan `encryptedSharedPreferences` (AES key di Android Keystore). Uji `run-as` pada build debug: tidak ada file preferensi berisi token | `docs/run-as-evidence.txt`, `test/fakes/fake_token_store.dart` + `test/auth_repository_test.dart` |
| R2 | Kebocoran kredensial lewat log | M1/M6 | Rendah | Tinggi | Ditutup | `redact()` untuk Bearer/token/api_key/password/nomor HP/email; `safeLog` bungkam saat `!kDebugMode`; payload FCM tidak dicatat | `test/logging_test.dart` (6 uji), cek logcat release |
| R3 | Tidak ada certificate pinning → MITM dengan CA tepercaya di perangkat | M5 | Sedang | Tinggi | Ditunda | Endpoint produksi kampus belum ada, jadi CA yang akan di-pin belum diketahui. Pinning tanpa backup pin & rencana rotasi justru berisiko memutus akses seluruh pengguna. Prasyarat: sertifikat/CA tetap dari TI kampus + staging | Akan diverifikasi dengan `badCertificateCallback` menolak sertifikat tak dikenal |
| R4 | Otorisasi masih bergantung klien (mock) | M3 | Tinggi | Tinggi | Ditunda | Belum ada backend nyata. Validasi di Dart hanya UX. Saat API kampus tersedia: uji IDOR (akses pengumuman milik NIM lain), 401/403, dan rotasi/cabut refresh token di server | Test negatif menyusul (`docs/security-review.md` §5) |
| R5 | Data akademik dapat terlihat pada screenshot/layar notifikasi | M6 | Sedang | Sedang | Diterima | `FLAG_SECURE` pada aktivitas mengganggu kebutuhan bukti (screenshot laporan) dan tidak ada data produksi. Mitigasi parsial: notifikasi hanya berisi judul, isi diambil saat dibuka (butuh unlock) | Dikaji ulang bila ada data produksi |
| R6 | Tidak ada deteksi root/emulator | M8 | Sedang | Sedang | Diterima | Untuk aplikasi pengumuman demo, deteksi root memberi rasa aman semu (mudah di-bypass) dan false positive tinggi pada ROM kustom (perangkat uji: Infinix/XOS). Prioritas rendah dibanding R3/R4 | Dikaji ulang bila fitur nilai/keuangan ditambahkan |
| R7 | Dependensi usang tanpa audit otomatis | M2 | Sedang | Sedang | Diterima (sementara) | Snapshot `pub outdated` & `pub deps` dibuat, tetapi belum ada Dependabot/CI dependency audit. Langkah berikutnya: job audit mingguan | `docs/pub-outdated.txt`, `docs/pub-deps.txt` |
| R8 | Binary mudah dianalisis | M7 | Sedang | Sedang | Ditutup | Build release dengan `--obfuscate --split-debug-info=build/symbols`; simbol disimpan lokal, tidak masuk repo | `docs/build-release.txt`, `git check-ignore build/symbols` |
| R9 | Signing key bocor | M1/M8 | Rendah | Tinggi | Ditutup | Keystore di luar repo (`~/keys/campus_notify-release.jks`), `key.properties` di-ignore `android/.gitignore`; workflow CI membuat file hanya bila secret tersedia dan menghapusnya setelah build (`if: always()`) | `git check-ignore -v android/key.properties`, SHA-256 sertifikat rilis di `docs/security-review.md` §3 |
| R10 | Backup / Device-to-Device Transfer memindahkan data | M6/M8 | Sedang | Tinggi | Ditutup | `allowBackup="false"`, `fullBackupContent="false"`, `dataExtractionRules` mengecualikan cloud-backup & device-transfer | `docs/manifest-evidence.txt` |
| R11 | Cleartext HTTP diizinkan | M5 | Rendah | Sedang | Ditutup | `usesCleartextTraffic="false"` + `network_security_config.xml` (cleartextTrafficPermitted=false, trust-anchors sistem) | `docs/manifest-evidence.txt` |
| R12 | Crash report memuat data pribadi | M6 | Rendah | Sedang | Diterima (sementara) | Crashlytics mengirim stack trace; pesan error yang dibangun dari input pengguna berpotensi memuat email. Sudah disanitasi pada log aplikasi, tetapi stack sistem belum difilter. Tindak lanjut: `setCustomKeysAndValues` hanya non-PII dan tinjau dashboard | Akses dashboard Firebase belum tersedia di lingkungan ini |

## Ringkasan posisi risiko

- Ditutup: R1, R2, R8, R9, R10, R11 (6 risiko, semua bukti terlampir).
- Diterima sadar: R5, R6, R7, R12.
- Ditunda karena prasyarat eksternal: R3 (CA produksi), R4 (backend nyata).

Dua risiko tertinggi yang masih terbuka adalah **R4 (otorisasi sisi klien)** dan
**R3 (tanpa pinning)** — keduanya tidak bisa ditutup dari sisi aplikasi saja dan
membutuhkan backend/infrastruktur kampus.
| R13 | Kredensial demo tertanam di binary rilis | M1/M9 | Rendah | Sedang | Ditutup | Field login dikosongkan (`login_page.dart`), string `rahasia123` dihapus dari sumber minggu 15 | `grep -rn "rahasia123" 15-week-15-secure-mobile-development/lib` → 0 hasil |
