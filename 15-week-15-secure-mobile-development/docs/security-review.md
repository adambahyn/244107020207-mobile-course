# Security Review — campus_notify (Minggu 15)

Ruang lingkup: branch `develop`, commit induk Minggu 12 `ea5744e`, project
`15-week-15-secure-mobile-development/campus_notify`, versi `1.3.0+4` (`versionName=1.3.0`, `versionCode=4`).
Dokumen pendamping: [`threat-model.md`](threat-model.md),
[`risk-register.md`](risk-register.md),
[`run-as-evidence.txt`](run-as-evidence.txt).

## 1. Temuan dan perbaikan

### F1 — kredensial sesi disimpan sebagai plaintext (M9)

Sebelum (Minggu 11):

```dart
class TokenStore {
  final _prefs = SharedPreferences.getInstance(); // shared_prefs, tidak terenkripsi
}
```

Sesudah — `lib/features/auth/data/datasources/token_store.dart`:

```dart
abstract interface class TokenStore { ... }

class SecureTokenStore implements TokenStore {
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
}
```

Bukti perangkat (`run-as-evidence.txt`):

- tidak ada `FlutterSharedPreferences.xml` sama sekali; yang ada hanya
  `FlutterSecureKeyStorage.xml`, `FlutterSecureStorage.xml`,
  `FlutterSecureStorageConfiguration:FlutterSecureStorage.xml`;
- nilai pada `FlutterSecureStorage.xml` berupa ciphertext base64, mis.
  `..._access_token">xMcwTrBbabtiZ729g4Mp9VskWyFcU1CJJBVDvrqobc1NnWK2BOLzzIace5YOrVaOZS06CHhLIsMz…`;
- `grep -rc rahasia123 shared_prefs` → tidak ada file yang memuat;
- `grep -rc example.ac.id shared_prefs` → tidak ada file yang memuat;
- `grep -c Bearer FlutterSecureStorage.xml` → `0`;
- sesudah menekan **Keluar**, isi `FlutterSecureStorage.xml` menjadi `<map />`
  (token benar-benar dihapus, bukan hanya dibersihkan di memori).

Catatan jujur: `shared_prefs/*.xml` adalah file milik plugin
`flutter_secure_storage`; nilainya terenkripsi AES-GCM dengan key di Android
Keystore, tetapi **nama key** (`access_token`, `refresh_token`) terlihat
plaintext. Itu metadata, bukan kredensial.

### F2 — token/API key berpotensi bocor lewat log (M1, M6)

`lib/core/logging.dart`:

```dart
void safeLog(String message, {String name = 'app', Object? error}) {
  if (!kDebugMode) return;                       // release: tidak ada log
  dev.log(redact(message), name: name, error: error);
}
```

`redact()` menutup: `Bearer …`, `token=…`, `api_key=…`, `password=…`,
nomor HP, dan email.

`lib/messaging/push_service.dart` sebelum/sesudah:

```dart
// sebelum: print('push payload: $message');   // isi notifikasi masuk logcat
// sesudah: hanya id pesan, isi payload tidak dicatat
safeLog('bg message id=${message.messageId}', name: 'fcm');
```

Bukti: `test/logging_test.dart` (4 uji: redaksi Bearer; redaksi api_key +
password; redaksi nomor HP + email; pesan biasa tetap utuh) dan `flutter test`
→ `00:36 +53: All tests passed!`.
Bukti runtime: lihat §4 (logcat build release kosong).

### F3 — kredensial konfigurasi ikut ter-commit (M1, M8)

`android/app/google-services.json` berisi `api_key` Firebase, `mobilesdk_app_id`,
`project_number`. Nilai Firebase client API key memang bukan rahasia (dilindungi
restricted API + paket), tetapi tidak boleh dipakai sebagai pola untuk secret
lain. Yang rahasia dipindah keluar dari sumber:

- API key layanan AI (`lib/features/ai/data/datasources/ai_key_store.dart`)
  diisi pengguna → secure storage, tidak ada konstanta key di `lib/`;
- base URL API (`lib/features/auth/data/datasources/api_client.dart`):

```dart
static const String baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://example-campus-api.test',
);
```

  sehingga deployment memakai `--dart-define=API_BASE_URL=https://api.kampus.ac.id`
  dan tidak ada endpoint internal hardcoded.

`grep -RIn --exclude-dir=build --exclude-dir=.dart_tool -E "(api[_-]?key|secret|password|token)" lib`
→ 47 baris, semuanya **nama variabel/fungsi** (`accessToken`, `_read('refresh_token')`,
`authHeader`) dan komentar; tidak ada literal kredensial. Output lengkap di
[`grep-secrets.txt`](grep-secrets.txt).

### F4 — transport & komponen Android (M5, M8)

`android/app/src/main/AndroidManifest.xml`:

```xml
android:allowBackup="false"
android:fullBackupContent="false"
android:dataExtractionRules="@xml/data_extraction_rules"
android:usesCleartextTraffic="false"
android:networkSecurityConfig="@xml/network_security_config"
```

`android/app/src/main/res/xml/network_security_config.xml`:

```xml
<base-config cleartextTrafficPermitted="false">
    <trust-anchors>
        <certificates src="system" />
    </trust-anchors>
</base-config>
<domain-config cleartextTrafficPermitted="false">
    <domain includeSubdomains="true">api.inferhub.dev</domain>
    <domain includeSubdomains="true">example-campus-api.test</domain>
    ...
</domain-config>
```

`android/app/src/main/res/xml/data_extraction_rules.xml` mengecualikan
`cloud-backup`, `device-transfer`, `transfer`, dan `debuggable` untuk seluruh
`shared_prefs`, `app_flutter`, `files`, `databases`.

Komponen: hanya `MainActivity` yang `exported="true"` (kewajiban launcher);
Aplikasi tidak mendeklarasikan `service`/`receiver`/`provider` sendiri — hasil
`grep -n "service|receiver" android/app/src/main/AndroidManifest.xml` kosong;
komponen FCM datang dari manifest merger plugin `firebase_messaging`, bukan dari
kode kami. Only `MainActivity` yang `exported="true"` dan itu wajib launcher.
Bukti teks: `manifest-evidence.txt`.

### F5 — binary tanpa proteksi (M7)

Build Minggu 14 menghasilkan `app-release.aab` tanpa obfuscation (symbol Dart
lengkap). Perbaikan:

```
flutter build apk --release --obfuscate --split-debug-info=build/symbols
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```

Hasil dan ukuran: `build-release.txt`. Pada Android, `--split-debug-info`
menghasilkan `build/symbols/app.android-arm.symbols`,
`app.android-arm64.symbols`, `app.android-x64.symbols` (bukan `app.sym` seperti
pada iOS). Folder `build/symbols` tidak masuk repo (tertakup `.gitignore` baris
`build/`). Catatan: release Dart memakai simbol terpisah, tetapi ELF native
masih memuat DWARF — warning build: `The generated ELF library contains
unobfuscated DWARF debugging information.`

### F6 — kredensial demo tertanam di dalam binary (M1, M9)

`login_page.dart` menginisialisasi form dengan nilai default:

```dart
final _email = TextEditingController(text: 'mahasiswa@polinema.ac.id');
final _password = TextEditingController(text: 'rahasia123');
```

Akibatnya string `rahasia123` ada di dalam APK/AAB rilis dan dapat diambil
langsung dari binary (`strings`/`unzip`), meski backend-nya mock. Perbaikan
Minggu 15: kedua field dikosongkan, kredensial demo dihapus dari sumber:

```dart
final _email = TextEditingController();
final _password = TextEditingController();
```

Dampak: `test/login_page_test.dart` dan `integration_test/app_test.dart` kini
mengisi field secara eksplisit (bukan mengandalkan isi awal). Bukti sumber:
`grep -rn "rahasia123" 15-week-15-secure-mobile-development/lib` → 0 hasil
(`docs/grep-secrets.txt`).

Bukti binary (APK rilis 1.3.0+4, sesudah perbaikan):

```
$ unzip -q app-release.apk -d w15apk && cd w15apk
$ grep -ac "rahasia123"        lib/arm64-v8a/libapp.so   -> 0
$ grep -ac "mahasiswa@polinema" lib/arm64-v8a/libapp.so  -> 0
$ grep -ac "Campus Notify"      lib/arm64-v8a/libapp.so  -> 2   (kontrol: string lain tetap ada)
```

Perbandingan dengan artefak pra-perbaikan tidak dapat diulang karena APK
1.0.0+1 sudah ditimpa build baru; temuan F6 murni dari pembacaan sumber.

## 2. Signing rilis

Sebelum: `signingConfig = signingConfigs.getByName("debug")` (TODO bawaan
Flutter). Sesudah (`android/app/build.gradle.kts`):

```kotlin
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKey = keystorePropertiesFile.exists()
signingConfigs { if (hasReleaseKey) create("release") { ... } }
signingConfig = if (hasReleaseKey) signingConfigs.getByName("release")
                else signingConfigs.getByName("debug")
```

- Keystore: `C:/Users/adamb/keys/campus_notify-release.jks` (di luar repo),
  alias `campus_notify`, RSA 2048, validitas 10000 hari.
- `android/key.properties` berisi path + password dan di-ignore
  (`git check-ignore -v android/key.properties` →
  `14-week-14-deployment-monitoring/campus_notify/android/.gitignore:12:key.properties`).
- Sertifikat rilis APK: DN `CN=Adam Bahy Maulana, OU=JTI Polinema, O=Polinema,
  L=Malang, C=ID`, SHA-256
  `6de1c1625a713aa8d6c20cd2533d27c861da361bf6dbe539fa49e3c11ce51a9e` — sama
  dengan output `keytool -list` pada keystore (lihat `signature-evidence.txt`).
- Pipeline CI (Minggu 13) hanya membuat `key.properties` bila
  `secrets.KEYSTORE_BASE64` terisi, lalu menghapusnya di step
  `if: always()`.

## 3. Privacy by design (UU 27/2022)

Data yang disimpan/dikirim: email login, token, kata sandi (hanya untuk
permintaan login, tidak disimpan), isi pengumuman, query pencarian, ID
pengumuman untuk analytics, preferensi push. Data yang **tidak** dikumpulkan:
nama lengkap, NIM, tanggal lahir, lokasi, nomor telepon. `SharedPreferences`
tidak lagi dipakai untuk data sensitif (F1).

## 4. Verifikasi runtime di perangkat

Perangkat uji: Infinix X6851 `121512545B015596`, Android 13, 1080×2436.

```
$ adb shell run-as com.example.campus_notify ls -la /data/data/com.example.campus_notify/shared_prefs
FlutterSecureKeyStorage.xml  FlutterSecureStorage.xml  ... (tidak ada FlutterSharedPreferences.xml)

$ adb logcat -c && flutter run --release -d 121512545B015596
$ adb logcat -d -s flutter:D        # build release: tidak ada output aplikasi
$ adb logcat -d -s flutter:V        # build debug   : ada baris log aplikasi
```

Hasil sebenarnya direkam di `build-release.txt` dan `logcat-evidence.txt`.

## 5. Uji keamanan yang belum bisa dijalankan di lingkungan ini

Kodelab meminta uji konkret berikut; statusnya jujur:

| Uji | Cara | Status |
|---|---|---|
| Token ditolak setelah logout/cabut sesi | request API dengan token lama | **terblokir** — backend masih mock (`example-campus-api.test`), tidak ada endpoint nyata; setelah sesi dicabut storage kosong (dibuktikan di §1 F1) |
| Refresh token kedaluwarsa / dicabut | simulasikan 401 | sebagian — `api_client.dart` menangkap 401 lalu menukar refresh token dan mengulang request sekali; bila refresh ditolak, `store.clear()` menghapus sesi; belum diuji terhadap server pencabut token |
| Peran/viewer mencoba akses (IDOR) | ubah `announcementId` milik NIM lain | **terblokir** — butuh otorisasi server |
| Proxy/interception (Charles, mitmproxy) | aktifkan CA di perangkat | **belum dijalankan** — butuh perangkat kedua/proxy; config menolak cleartext dan hanya CA sistem, jadi server tak dikenal gagal |
| Backup adb / device transfer | `adb backup -f campus.ab com.example.campus_notify` | **belum dijalankan** — `allowBackup="false"` membuat permintaan diabaikan; perintahnya didokumentasikan di §6 |
| MobSF | `docker run --rm -p 8000:8000 opensecurity/mobile-security-framework-mobsf` | **tidak tersedia** di mesin ini (tidak ada Docker/MobSF); langkahnya dicatat di §6 |

## 6. Langkah yang direkomendasikan untuk reviewer

```bash
# 1. Audit dependensi
cd 15-week-15-secure-mobile-development/campus_notify
flutter pub outdated > /tmp/pub-outdated.txt
flutter pub deps --style=compact > /tmp/pub-deps.txt

# 2. Cari kredensial di sumber
grep -RIn --exclude-dir=build --exclude-dir=.dart_tool \
  -E "(api[_-]?key|secret|password|token)" lib

# 3. Build release dengan proteksi
flutter build apk --release --obfuscate --split-debug-info=build/symbols

# 4. Periksa isi paket (tanpa gitleaks, gunakan grep)
mkdir -p /tmp/apk && cd /tmp/apk && unzip -o <path>/app-release.apk >/dev/null
grep -RIl "Bearer\|rahasia123\|api_key" . || echo "(tidak ada string kredensial)"

# 5. Backup harus ditolak
adb backup -f /tmp/campus.ab com.example.campus_notify   # hasil: ~0 byte / diabaikan

# 6. Pindai MobSF (opsional)
docker run --rm -p 8000:8000 opensecurity/mobile-security-framework-mobsf
# lalu unggah app-release.apk ke http://localhost:8000
```

## 7. AI Challenge (kodelab §11)

Prompt yang dipakai: *"Review folder campus_notify untuk risiko keamanan mobile
(Minggu 15): penyimpanan token, logging, transport, backup, signing,
kepatuhan PDP/UU 27/2022. Berikan temuan OWASP Mobile Top 10 dengan bukti
berkas:baris dan perbaikan konkret, serta usulan pengujian."*

Diterima setelah diverifikasi:
- `TokenStore` tanpa enkripsi → secure storage (dibuktikan `run-as`);
- `print` payload push di `push_service.dart` → `safeLog` tanpa payload;
- logging aktif di release → gerbang `kDebugMode`;
- TODO signing debug → signing kondisional + keystore luar repo;
- backup/transfer diizinkan bawaan → `allowBackup=false` + `data_extraction_rules`.

Ditolak atau diubah setelah verifikasi:
- saran "tambah certificate pinning sekarang" — ditolak untuk saat ini karena
  CA/endpoint produksi kampus belum ada dan tidak ada backup pin (berisiko
  mengunci seluruh pengguna); dicatat sebagai R3 `ditunda`;
- saran "hapus `google-services.json` dari repo" — diubah: file itu konfigurasi
  publik yang dibutuhkan build Android; yang dirahasiakan dipindah ke
  secure storage/dart-define;
- saran "tambahkan root & emulator detection" — ditolak (rasa aman semu,
  false positive pada ROM XOS perangkat uji) → R6 diterima sadar;
- saran "simpan token di flutter_riverpod state saja" — ditolak: sesi harus
  bertahan setelah aplikasi ditutup; pilihan jatuh ke secure storage.

Refactoring: `TokenStore` dijadikan `abstract interface class` sehingga pengujian
memakai `FakeTokenStore` tanpa platform channel (`test/fakes/`), dan semua log
aplikasi disatukan lewat `safeLog`/`redact` alih-alih `print` tersebar.
