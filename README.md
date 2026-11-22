# warrieck

Aplikasi Flutter workout timer dengan dukungan AMRAP, FOR TIME, TABATA, EMOM, workout custom, saved timer, history, reminder, dark mode, dan wakelock.

Library workout mendukung pencarian berdasarkan nama, deskripsi, kategori, atau tipe timer, serta filter All, Favorites, dan Recent. Recent mempertahankan urutan terbaru; pencarian dan filter dapat digunakan bersamaan.

## Mulai development

Setelah menginstal Flutter SDK dan Chrome, jalankan dari root repositori:

```bash
flutter pub get
flutter run -d chrome
```

Firebase bersifat opsional untuk menjalankan alur lokal. Panduan agent, QA interaktif, konvensi Dart, dan hook lokal ada di [AGENTS.md](AGENTS.md).

## Backend Firebase

Integrasi Firebase tersedia untuk Android dan bersifat optional saat runtime:

- Anonymous Authentication untuk membuat identitas user perangkat.
- Firestore untuk menyinkronkan workout, saved timer, history, dan settings.
- SharedPreferences tetap menjadi fallback jika Firebase belum dikonfigurasi, autentikasi gagal, Firestore tidak tersedia, atau perangkat offline.
- Data user berada di `users/{uid}` dan dilindungi oleh `firestore.rules`.

Baca [FIREBASE_SETUP.md](FIREBASE_SETUP.md) untuk prasyarat Firebase Console dan status platform.

## Versi website

Website Flutter sudah tersedia dan memakai mode local-first:

- `SharedPreferences` menyimpan data browser melalui storage browser, sehingga workout,
  saved timer, history, dan settings tetap tersedia setelah reload pada browser yang sama.
- Firebase web belum diaktifkan karena `FirebaseOptions` web dan akses project belum tersedia.
- Data local browser bukan database cloud. Data tidak otomatis berpindah ke browser atau
  perangkat lain.

Jalankan website saat development:

```bash
flutter run -d chrome
```

Buat artifact production:

```bash
flutter build web --release --no-pub --no-web-resources-cdn
```

Hosting assets are built locally so Flutter rendering does not require the CanvasKit CDN.
Firebase Web still loads the Firebase JS SDK from Google's CDN; a network or browser
extension that blocks `www.gstatic.com` can still prevent Firebase initialization.

Detail pilihan database dan deployment ada di [WEB_DEPLOYMENT.md](WEB_DEPLOYMENT.md).

## Verifikasi

Periksa format Dart dan coverage sebelum mengirim perubahan:

```bash
dart format --output=none --set-exit-if-changed lib test tool
dart run tool/check_source_limits.dart
dart run tool/check_complexity.dart
dart run tool/check_agent_docs.dart
flutter analyze
flutter test --coverage
dart run tool/check_coverage.dart
```

```text
flutter build apk --debug
flutter build web
```

Semua perintah di atas sudah lulus. Android masih menampilkan peringatan bahwa Gradle 8.12.0 akan segera tidak didukung Flutter. Web menampilkan peringatan informatif WASM dry run.

Acceptance web artifact juga lulus melalui server lokal: halaman `Warrieck` memuat Flutter host dan canvas pada route utama `/#/`, serta tidak menghasilkan JavaScript error. Firebase web dilewati sampai `FirebaseOptions` web tersedia, sehingga aplikasi memakai fallback lokal.
