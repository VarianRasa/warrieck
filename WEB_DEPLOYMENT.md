# Website dan pilihan database Warrieck

## Status saat ini

Versi website sudah dapat dijalankan dari codebase Flutter yang sama dengan Android:

```bash
flutter run -d chrome
```

Build untuk hosting:

```bash
flutter build web --release --no-pub --no-web-resources-cdn
```
`--no-web-resources-cdn` menempatkan CanvasKit di dalam `build/web/canvaskit/` agar renderer tidak bergantung pada `www.gstatic.com`. Firebase Web tetap memuat SDK Auth/Firestore dari Google CDN.

Artifact berada di `build/web`. Sajikan folder tersebut dengan static web server:

```bash
python -m http.server 8080 --directory build/web
```

Buka `http://127.0.0.1:8080`.

## Pilihan database

### 1. `SharedPreferences` dan storage browser

Ini adalah pilihan yang aktif sekarang. Pada Android/iOS, data disimpan secara lokal. Pada
web, implementasi plugin menyimpan key-value di storage browser.

Kelebihan:

- Tidak memerlukan server atau akun cloud.
- Website tetap dapat dipakai offline.
- Cocok untuk data kecil seperti workout, timer, history, dan settings.

Batasan:

- Data hanya ada pada browser/perangkat tersebut.
- Pengguna dapat menghapusnya lewat pengaturan browser.
- Tidak cocok untuk login multi-user atau sinkronisasi antarperangkat.

### 2. SQLite atau Drift

SQLite bagus untuk database lokal terstruktur pada Android/iOS. Namun SQLite native tidak
langsung berjalan di browser. Untuk web diperlukan adapter WASM/IndexedDB dan konfigurasi
tambahan.

SQLite/Drift layak dipilih jika aplikasi memerlukan query lokal yang lebih kompleks, banyak
data, migrasi schema, atau pencarian/filter yang berat. SQLite saja tetap tidak menyediakan
sinkronisasi cloud.

### 3. Supabase PostgreSQL

Untuk alternatif Firebase yang mendukung website dan sinkronisasi lintas perangkat, pilihan
yang direkomendasikan adalah Supabase:

- PostgreSQL sebagai database cloud.
- Authentication dan Row Level Security.
- SDK Flutter atau REST API.
- Bisa dipakai Android, iOS, dan web.

Migrasi ke Supabase membutuhkan project URL, publishable/anon key, desain tabel, policy RLS,
dan keputusan authentication. Credentials tersebut tidak boleh ditebak atau ditulis sebagai
secret server di aplikasi Flutter.

### Rekomendasi untuk Warrieck

Gunakan arsitektur dua lapis:

1. `SharedPreferences` tetap menjadi fallback local-first agar website langsung berjalan.
2. Tambahkan Supabase sebagai backend cloud jika sinkronisasi antarperangkat benar-benar
   diperlukan.

Jangan mengganti SharedPreferences dengan SQLite hanya untuk membuat website. SQLite tidak
   menyelesaikan kebutuhan cloud, sedangkan storage browser yang sekarang sudah cukup untuk
   fitur data Warrieck.

## Deployment static hosting

Build:

```bash
flutter build web --release --no-pub --no-web-resources-cdn
```

Upload seluruh isi `build/web` ke static hosting. Contoh umum:

- Cloudflare Pages: pilih output directory `build/web`.
- Netlify: publish directory `build/web`.
- Vercel: deploy `build/web` sebagai static output.
- GitHub Pages: publish isi `build/web` dari workflow atau branch deployment.
- Firebase Hosting: set public directory ke `build/web` setelah login ke project `warrieck-timer` yang benar.
Hash URL dipakai oleh router Flutter, sehingga route dapat di-refresh langsung dari hosting.
Gunakan `--no-web-resources-cdn` agar CanvasKit dilayani dari Firebase Hosting sendiri.
Firebase Web SDK masih mengambil Auth/Firestore scripts dari Google CDN; jika halaman kosong,
periksa tab Console dan Network untuk kegagalan SDK, storage browser, atau ekstensi pemblokir.

## Verifikasi lokal

```bash
flutter analyze --no-pub
flutter test --no-pub
flutter build web --release --no-pub --no-web-resources-cdn
python -m http.server 8080 --directory build/web
```

Timer visual verification in a release browser: standalone AMRAP countdown and elapsed
labels advance after Start; Pause freezes both values and Start resumes them. A saved
one-minute workout AMRAP also advances elapsed and phase countdown values, pauses,
holds the visible values, and resumes. Timer widget tests cover standalone countdown,
no-cap FOR TIME elapsed, library-started AMRAP, and workout pause/resume.

Verifikasi yang sudah dilakukan: seluruh route Hosting (`/`, `/history`, `/settings`, dan timer setup) memberi HTTP 200; browser live memuat `/#/`, menginisialisasi Firebase Web dan anonymous sign-in; kemudian Settings > Coba lagi menampilkan `Tersinkron` dengan timestamp terbaru. Network panel merekam Firestore Listen/Write requests berstatus HTTP 200, tanpa error JavaScript. Hosting live: `https://warrieck-timer.web.app`.
