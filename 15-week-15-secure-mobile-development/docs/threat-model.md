# Threat Model — campus_notify (Minggu 15)

Metode: empat pertanyaan dari codelab (aset, penyerang, jalur serangan, kontrol)
dipetakan ke OWASP Mobile Top 10 (2024), lalu diberi nilai `likelihood` ×
`impact`. Ruang lingkup: aplikasi Flutter `campus_notify` pada perangkat Android
milik mahasiswa; backend API kampus masih mock (base URL
`https://example-campus-api.test`).

## 1. Aset

| ID | Aset | Klasifikasi (kodelab §7.2) | Kenapa bernilai |
|---|---|---|---|
| A1 | Access token & refresh token sesi | Terbatas | Membaca seluruh data akademik pemilik akun bila dicuri |
| A2 | API key layanan AI (InferHub) | Terbatas | Pemakaian kuota/berbayar atas nama mahasiswa |
| A3 | Email + NIM + identitas pengumuman | Konfidensial (data pribadi, UU 27/2022) | Penyalahgunaan identitas |
| A4 | Riwayat pencarian pengumuman | Internal | Preferensi pribadi, bukan rahasia sistem |
| A5 | Keystore penanda tangan rilis | Terbatas | Jika bocor, penyerang dapat menerbitkan update palsu |
| A6 | Notifikasi FCM (pesan push) | Internal | Bocor ke layar kunci = kebocoran ringan |

## 2. Ancaman dan jalur serangan

| ID | Aset | Ancaman (OWASP) | Jalur serangan | Kontrol yang sudah ada | Risiko awal |
|---|---|---|---|---|---|
| T1 | A1 | M9 Insecure Data Storage | Perangkat di-root / backup adb → baca `shared_prefs` | `flutter_secure_storage` (`encryptedSharedPreferences`, Keystore Android), bukan SharedPreferences | Tinggi → Rendah |
| T2 | A1, A2 | M1 Improper Credential Usage | Logcat / crash report memuat token | `lib/core/logging.dart`: redaksi `Bearer`, `token=`, `api_key=`, `password=`, nomor HP, email; `safeLog` bungkam di build release; payload FCM tidak pernah dicatat | Tinggi → Rendah |
| T3 | A2 | M1 / M8 Security Misconfiguration | API key tertanam di sumber atau ter-ekstrak dari binary | Key diisi pengguna lewat UI, disimpan di secure storage; tidak ada konstanta key di `lib/` (dibuktikan `grep -RIn`, lihat `grep-secrets.txt`) | Sedang → Rendah |
| T4 | A1, A3 | M5 Insecure Communication | Sniffing HTTP di jaringan kampus publik | `android:usesCleartextTraffic="false"` + `network_security_config.xml` (hanya CA sistem, tanpa pengecualian) | Tinggi → Rendah |
| T5 | A1, A3 | M6 Inadequate Privacy Controls | Backup Android / Device Transfer memindah token & data akademik ke perangkat lain | `allowBackup="false"`, `fullBackupContent="false"`, `data_extraction_rules.xml` mengecualikan cloud-backup dan device-transfer | Tinggi → Rendah |
| T6 | seluruh kode | M7 Insufficient Binary Protections | `apktool`/`jadx` membaca logika dan string | Build `--release --obfuscate --split-debug-info=build/symbols`; simbol disimpan terpisah, tidak di repo | Sedang → Rendah-sedang |
| T7 | A5 | M1 / M8 | Keystore masuk repo atau CI log | `android/.gitignore` sudah menutup `key.properties`, `*.jks`, `*.keystore`; keystore lokal berada di luar repo (`~/keys/`); CI membaca dari secret dan menghapus file setelah build | Sedang → Rendah |
| T8 | A1 | M3 Insecure Authentication/Authorization | Klien memeriksa peran/akses sendiri; IDOR pada endpoint pengumuman | Validasi klien hanya untuk UX; dokumentasi bahwa otorisasi wajib di server — **belum ada server nyata untuk mengujinya** | Tinggi → **Tinggi (diterima, menunggu backend)** |
| T9 | A1 | M5 (turunan) | MITM dengan sertifikat tepercaya palsu (CA korporat di perangkat) | Tidak ada certificate pinning — **belum diterapkan** | Sedang → **Sedang (diterima, lihat risk-register R3)** |
| T10 | aplikasi | M2 Inadequate Supply Chain | Dependensi usang/tak terpelihara | `flutter pub outdated` + `flutter pub deps --style=compact` dicatat (`pub-outdated.txt`, `pub-deps.txt`) | Sedang → Sedang (butuh CI dependency audit berkala) |
| T11 | A1 | M10 Insufficient Cryptography | Enkripsi buatan sendiri / kunci hardcoded | Tidak ada kriptografi manual; enkripsi storage diserahkan ke platform (Keystore/AES-GCM plugin) | Rendah → Rendah |

## 3. Pertahanan berlapis yang tersisa setelah hardening

Penyimpanan (Keystore) → komunikasi (TLS + network security config) →
output (redaksi log, logging mati di release) → artefak (obfuscation, simbol
terpisah) → distribusi (signing key di luar repo, AAB tidak dipublikasikan
umum) → pemantauan (Crashlytics, event Analytics non-pribadi dari Minggu 14).

## 4. Yang sengaja tidak dilakukan

- **Certificate pinning**: belum ada CA/endpoint produksi milik kampus untuk
  di-pin; salah pin = seluruh pengguna kehilangan akses saat rotasi sertifikat.
  Ditunda dengan rencana di `risk-register.md` (R3).
- **FLAG_SECURE pada layar login**: menambah bukti visual tapi mengganggu
  screenshot laporan; dicatat sebagai risiko diterima (R5).
- **Root/jailbreak detection**: aplikasi demo; belum ada nilai bisnis nyata yang
  dipertaruhkan dan false positive tinggi (R6).
- **Pemindaian MobSF**: tidak terpasang di mesin ini dan bukan syarat
  jobsheet; langkahnya didokumentasikan agar bisa diulang (R7).
