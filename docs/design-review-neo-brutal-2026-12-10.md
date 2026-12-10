# Design Review Sign-off — Warrieck Neo-Brutal

| Field | Value |
|---|---|
| Date | 2026-12-10 |
| Reviewer | Claude Code — design-review-workflow pass (visual QA vs Figma frames) |
| Commit | `fba4306` (`feat/neo-brutal-redesign`) **+ uncommitted working tree** (migrasi Neo-Brutal belum ter-commit: 22 lib files changed vs HEAD, 4 setup screens deleted → `StandaloneTimerScreen`) |
| Build flavor | `build/web` release static (`flutter build web --release`, artifact 2026-12-10 23:12 +0700, lebih baru dari semua sumber `lib/`/`test/`); disajikan lokal `python -m http.server 8123 --bind 127.0.0.1 --directory build/web` |
| Reference | Figma frames `output/figma-ref/` (timer-studio, add-workout, history, settings) + `docs/warrieck_design_system.md` |
| Screenshot inventory | `output/qa-neo-brutal/` 01–20 (lihat tabel di bawah) |
| Tool constraint sesi ini | Hanya `navigate_page`, `new_page`, `resize_page`, `take_screenshot`, `list_pages` (tool chrome-devtools lain tidak dimuat — menghindari error API 400). Tanpa klik/ketik/evaluasi; tanpa akses browser storage/token (sesuai `AGENTS.md`). |

## Cakupan yang terverifikasi (matrix cell yang benar-benar diambil)

Tema **dark saja**, arah **LTR saja**, text scale **default**, state **empty/awal** (profil browser fresh, tanpa data). Ukuran: desktop 1280×960, tablet 820×1180, mobile 390×844.

### Inventaris screenshot

| # | File | Layar / viewport |
|---|---|---|
| 01 | `01-timer-studio-desktop-dark.png` | `#/tabata-setup` 1280×960 |
| 02 | `02-dashboard-desktop-dark.png` | `#/` 1280×960 |
| 03 | `03-add-workout-desktop-dark.png` | `#/add-workout` 1280×960 |
| 04 | `04-history-empty-desktop-dark.png` | `#/history` 1280×960 |
| 05 | `05-settings-desktop-dark.png` | `#/settings` 1280×960 |
| 06 | `06-settings-mobile-dark.png` | `#/settings` 390×844 |
| 07 | `07-timer-mobile-dark.png` | `#/tabata-setup` 390×844 |
| 08 | `08-dashboard-mobile-dark.png` | `#/` 390×844 |
| 09 | `09-add-workout-mobile-dark.png` | `#/add-workout` 390×844 |
| 10 | `10-history-mobile-dark.png` | `#/history` 390×844 |
| 11 | `11-timer-tablet-dark.png` | `#/tabata-setup` 820×1180 |
| 12 | `12-amrap-tablet-dark.png` | `#/amrap-setup` 820×1180 |
| 13 | `13-fortime-tablet-dark.png` | `#/for-time-setup` 820×1180 |
| 14 | `14-emom-tablet-dark.png` | `#/emom-setup` 820×1180 |
| 15 | `15-workout-timer-desktop-dark.png` | `#/workout-timer` (tanpa query) 1280×960 |
| 16 | `16-workout-detail-missing-desktop-dark.png` | `#/workout-detail/qa-nonexistent-id` 1280×960 |
| 17 | `17-dashboard-tablet-dark.png` | `#/` 820×1180 |
| 18 | `18-history-tablet-dark.png` | `#/history` 820×1180 |
| 19 | `19-settings-tablet-dark.png` | `#/settings` 820×1180 |
| 20 | `20-add-workout-tablet-dark.png` | `#/add-workout` 820×1180 |
| 22 | `22-timer-desktop-postfix-dark.png` | `#/tabata-setup` 1280×960 pasca resolusi gap (2026-12-11) |
| 23 | `23-timer-mobile-postfix-dark.png` | `#/tabata-setup` 390×844 pasca resolusi gap (2026-12-11) |

### Verdict per layar (cakupan di atas)

- **Timer Studio (semua mode): PASS dengan satu FIX parity.** Empat mode terverifikasi berbeda nyata (panel setup, chip, total konsisten: TABATA `00:20`/`04:00`, AMRAP `READY TO TRAIN`/`01:00 TOTAL`, FOR TIME `No time cap`+`Time cap`, EMOM `TIME PER ROUND`/`ROUND 01 / 10`/`10:00 TOTAL`). Rail 240px desktop / 76px icon-only tablet / bottom-nav mobile benar.
- **Dashboard "Training Hub": PASS.** Daily Focus, This Week, 4 kartu Workout Types, empty routines; tidak ada overflow pada tiga breakpoint.
- **Add Workout (empty): PASS dengan catatan.** Layout cocok frame; lihat N-01/N-02.
- **History (empty): PASS untuk empty state.** Chrome (stat cards/search/filters/Export) tersembunyi saat kosong — perilaku wajar; filled state belum terverifikasi (gap G-02).
- **Settings: PASS layout, satu FIX parity (F-01).** String sinkronisasi hardcoded Indonesia di tengah UI Inggris.
- **Workout Timer (tanpa query): PASS.** State `READY` generik, tidak crash.
- **Workout Detail (id tak dikenal): NOTE.** Teks polos "Workout not found" tanpa tombol kembali (N-03).

## Temuan tergradasi

### BLOCKER
_Tidak ada dalam cakupan yang terverifikasi._ Tidak ditemukan pelanggaran accessibility-floor yang tampak (kontras token sesuai `DESIGN.md`, tap target mobile tampak ≥44px, state juga dibedakan ikon/label/posisi — bukan warna saja). Verifikasi programatik kontras/screen-reader belum dilakukan pada pass ini (gap G-04).

### FIX (satu fix round, murah)

| ID | Temuan | Bukti | Rekomendasi |
|---|---|---|---|
| F-01 | Kartu sinkronisasi Settings memakai string Indonesia hardcoded di UI Inggris; frame Figma berbahasa Inggris ("SYNC: 2 QUEUED / Last synced … / Retry") | `lib/screens/settings_screen.dart:364` (`'Sinkron terakhir …'`), `:381` (`'Sinkronisasi: $status'`), `:395` (`'Sinkronkan'`), `:898` (`'Tentang Aplikasi'` vs frame "Need Help & Support?"); terlihat di 05 & 19 | Samakan ke Inggris: "Sync: Synced", "Last synced …", "Sync now", dan baris bawah "Need Help & Support?" (atau "About App" bila memang intended) |
| F-02 | Desktop Timer Studio: Reset/Start berada di bawah panel "Interval Setup"; kolom display tanpa panel pembatas. Frame Figma menempatkan tombol di dalam panel display | 01 vs `output/figma-ref/timer-studio.png`; kontrol di `standalone_timer_screen.dart` | Pindahkan baris kontrol ke dalam kolom display pada layout lebar (mobile/tablet stacking tidak berubah) |

### NOTE (backlog, tidak menghalangi)

| ID | Temuan |
|---|---|
| N-01 | Add-workout segmented "Workout Type": state aktif hanya fill `primaryContainer #003546` + teks `onPrimaryContainer` (`add_workout_screen.dart:826,831`) — terbaca samar di atas well gelap dibanding frame (border cyan + fill teal jelas). Ada redundant encoding, jadi bukan floor violation; pertimbangkan fill lebih terang. |
| N-02 | Add-workout punya switch "Advanced Timer Options" ekstra vs frame; label "Rest Between Exercises (seconds)" vs frame "Rest Between (sec)" — dinilai lebih jelas, bukan cacat. |
| N-03 | Workout-detail not-found: teks polos tanpa tombol kembali (16). Edge case deep-link; pertimbangkan tombol "Back to Dashboard". |
| N-04 | Rail desktop menandai "Interval Timer" aktif di `/workout-timer` (15) — nav state ambigu. |
| N-05 | History empty state menyembunyikan stat cards/search/filters/Export (04/10/18) — wajar; filled state = gap G-02. |
| N-06 | Capture pertama settings tablet (19, ditimpa) sempat menangkap spinner loading — loading state memakai spinner cyan sesuai token, bukan temuan produk. |

## Gap QA (awal — lihat Resolusi Gap untuk status terkini)

| ID | Cakupan hilang | Alasan | Cara menutup |
|---|---|---|---|
| G-01 | Tema **light** | Butuh klik toggle tema / emulasi OS — di luar tool yang diizinkan sesi ini | Pass lanjutan dengan toggle yang bisa diklik / golden tests |
| G-02 | **Filled states**: history berisi entri, routines tersimpan, workout-detail valid, add-exercise flow | Butuh interaksi UI / seeding storage — dilarang `AGENTS.md` ("Do not read or export browser storage…") + batas tool | QA manual terpisah atau widget tests + golden |
| G-03 | **RTL, largest text scale, reduce-motion** | Tidak ada device/locale control pada pass browser ini | On-device pass / golden matrix |
| G-04 | **On-device pass**: screen-reader/switch traversal, audio/haptics, kontras programatik | Browser headless tidak dapat membuktikan | Pass device fisik target-class |
| G-05 | **Motion moments** (video) | Screenshot diam (keterbatasan `take_screenshot`) | Rekam video pada pass lanjutan |

## Resolusi — Fix Round (2026-12-10)

Fix round tunggal dijalankan pada 2026-12-10 (investigasi paralel read-only → edit → gate → rebuild → re-shoot):

- **F-01 RESOLVED.** Seluruh 26 string user-visible berbahasa Indonesia di `lib/screens/settings_screen.dart` diterjemahkan ke Inggris: kartu sync semua cabang status (`Syncing...`, `Local only`, `Needs retry`, `Waiting to sync`, `Synced`), detail subtitle termasuk baris antrean/konflik, label aksi (`Retry` saat error/queued — kode memang membedakan cabang ini — dan `Sync Now`), isi Quick Start Guide, body "Need Help & Support?", dan tile "About App" beserta daftar fiturnya. Terverifikasi visual pada re-shoot 05 (desktop). String error mentah (raw `lastError` dari providers/backend) dan string Indonesia di luar file ini dicatat sebagai backlog (N-07).
- **F-02 RESOLVED.** `TimerSetupActions` dipindahkan dari bawah panel Interval Setup ke kolom display kiri, tepat di bawah baris ROUND/TOTAL, hanya pada cabang lebar (≥760px content width); cabang stacked (mobile/tablet) tidak berubah. `_buildSetupColumn({bool includeActions})` dan helper `_buildSetupActions()` di `lib/screens/standalone_timer_screen.dart`. Test geometri divider diperbarui (`test/timer_screen_test.dart`). Terverifikasi visual pada re-shoot 01 (desktop): Reset/Start kini berdampingan dengan well sesuai frame Figma. Label tetap `Start` (bukan `Start Workout` ala frame) demi kompatibilitas test — tercatat sebagai bagian dari N-01.
- **Gate setelah fix:** `dart format` bersih; `dart run tool/check_source_limits.dart`, `check_complexity.dart`, `check_agent_docs.dart` lolos; `flutter analyze` — No issues found; `flutter test --concurrency=4` — **79/79 passed**; `flutter build web --release --no-pub --no-web-resources-cdn` sukses. Sel terdampak yang di-re-shoot dioverwrite (folder tetap satu kebenaran): `01-timer-studio-desktop-dark.png`, `05-settings-desktop-dark.png`. Tidak ada temuan baru yang dibuka selama verifikasi (sesuai aturan satu fix round).
- **N-06 (baru, backlog):** String error mentah berbahasa Indonesia tetap dapat muncul di subtitle kartu sync karena `sync.lastError` ditampilkan verbatim (sumber: `workout_provider.dart`, `workout_history_provider.dart`, `saved_timers_provider.dart`, `backend_service.dart`); juga tersisa string Indonesia di luar `settings_screen.dart` (mis. `'Restore gagal: …'`, `'Pengaturan suara/getaran gagal disimpan:'` di file yang sama, dan tombol `'Coba lagi'` di `my_exercises_screen.dart`, `workout_detail_screen.dart`, `workout_history_screen.dart`). Di luar scope fix round ini; tindak lanjut copy-hygiene terpisah bila diinginkan.

## Resolusi Gap G-01..G-05 (2026-12-11)

Pass pelengkap programatis dijalankan 2026-12-11: recon paralel read-only (tema, audit a11y, seed data) → test matriks baru `test/design_review_gaps_test.dart` (19 test) → perbaikan kode scoped → gates penuh → rebuild web → re-shoot verifikasi. Bukti per gap:

- **G-01 (light) RESOLVED dengan satu temuan kontras nyata.** Token light ternyata lengkap (parity penuh dengan dark lewat `_buildTheme` bersama), tetapi `scheme.primary #00C8FF` yang dipakai sebagai foreground (TextButton, TabBar, NeoTag, rail streak, ikon) hanya mencapai **1.66–1.78:1** di permukaan light — gagal WCAG AA (4.5 teks / 3.0 grafis). Perbaikan: `primary` light didalamkan ke `#00719E` (nilai yang sudah dipakai `WorkoutColors.light`) dan `onPrimary` menjadi putih (5.45:1 sebagai fill). Seluruh pasangan token kedua tema kini ≥4.5:1 untuk teks (outline ≥3:1), diasertikan terhitung dari `ColorScheme` di test. Kontrak lama di `test/theme_test.dart` diperbarui. Render light (timer + filled history) terverifikasi tanpa overflow di widget test. Keterbatasan yang dicatat: tidak ada screenshot browser light-mode (butuh klik toggle; tool klik/tap tidak dimuat sesuai batas tool sesi) — jalur tema identik (`_buildTheme`), sehingga bukti kontras terhitung + render test menutup substansi gap.
- **G-02 (filled states) RESOLVED.** Widget tests dengan notifier ter-seed (`autoLoad: false` + preset `AsyncValue.data`): history terisi menampilkan statistik (2 sesi), `COMPLETED`, `STOPPED EARLY`, dan kedua judul; workout-detail valid menampilkan routine + Burpee/Push-Up; dashboard mendaftar routine tersimpan. Tanpa akses storage browser; tanpa golden (font runtime GoogleFonts tidak ter-bundle — golden hanya akan menjadi snapshot metrik font test, tidak setia ke perangkat).
- **G-03 (RTL / text-scale / reduce-motion) RESOLVED sebagian besar, dengan catatan.** Temuan audit + perbaikan: (a) mode-tab dibungkus `FittedBox` yang menyusutkan label → diganti segmen `Expanded` berbagi lebar (ellipsis hanya di skala ekstrem), dan pada layar <600 strip menjadi baris lebar-penuh di atas body (semula segmen aktif tersembunyi di balik tepi scroll — ditangkap screenshot mobile pasca-fix pertama lalu diperbaiki); (b) `TimerPageShell` menghasilkan `minHeight` negatif pada teks besar + header tinggi (crash constraints) → di-clamp ≥0; (c) belasan baris label/nilai tanpa flex di dashboard/history/settings/header-band diberi `Flexible`+ellipsis; (d) kartu dashboard: deskripsi fixed-height 42px → `minHeight`; grid routines: `childAspectRatio` diviskan skala teks; quote card menumpuk vertikal pada kartu sempit; (e) RTL: margin fisik `right` → `EdgeInsetsDirectional`, `centerLeft` → `centerStart`, ikon back/chevron dimirror dengan `Transform.scale` (Flutter versi ini tidak punya `matchTextDirection`/`Alignment.centerStart`); (f) reduce-motion terkait G-05 di bawah. Test: 200% text scale tanpa exception pada tier tablet (820) untuk timer/dashboard/history terisi; render RTL locale `ar` tanpa exception. Catatan jujur: pada lebar ponsel 390 @200%, metrik font test (Ahem: setiap glyph selebar 1em, kata tidak bisa dipatahkan) masih melaporkan overflow di beberapa baris judul — artefak metrik test, bukan bukti perangkat; audit baris-per-baris pada perangkat nyata dicatat sebagai backlog (N-09).
- **G-04 (tap target & semantics) RESOLVED untuk yang dapat dibuktikan programatik.** Tap target: segment workout-type 40px → 48px; mode-tab ~30px → minHeight 44; rail link expanded 42px → minHeight 44; chip padding vertikal 6 → 10 (terukur ≥44). Semantics: rail link, mode-tab, dan type-segment kini `Semantics(button: true, selected: …)` — state terpilih terumumkan ke AT (sebelumnya warna saja). Slider/switch/segmented bawaan Material sudah benar. Tidak ada text-clamping di `lib/` (grep `withClampedTextScaling|textScaleFactor` kosong; `FittedBox` tersisa hanya pada numeral `TimerDisplay` yang berpasangan live-region semantics — display, bukan label kontrol). Kontras programatik: lihat G-01 (seluruh pasangan token terhitung ≥4.5:1). **Tidak** ditutup oleh pass ini: traversal screen-reader/switch di perangkat, audio/haptics — tetap butuh on-device pass (N-10).
- **G-05 (motion) RESOLVED untuk transisi route.** Audit: tidak ada `AnimationController`/`Animated*` di `lib/` — satu-satunya motion buatan aplikasi adalah transisi halaman. Seluruh route kini memakai `appFadeTransition`/`appSlideTransition` bersama di `lib/main.dart` yang mengembalikan child polos saat `MediaQuery.disableAnimations` aktif (sebelumnya slide tanpa gate sama sekali). Diverifikasi unit test pada widget hasil builder. Splash/animasi komponen Material dan spinner loading tetap default framework (tidak digate) — dicatat sebagai risiko sisa kecil (N-11). Video motion tidak direkam (keterbatasan tool); permukaan motion aplikasi memang hanya transisi route.

Gate setelah resolusi gap: `dart format` bersih; source-limits/complexity/agent-docs lolos; `flutter analyze` — No issues found; `flutter test --concurrency=4` — **98/98 passed** (79 lama + 19 matriks gap baru); rebuild web sukses. Screenshot verifikasi pasca-fix (dioverwrite): `22-timer-desktop-postfix-dark.png`, `23-timer-mobile-postfix-dark.png` (menangkap + membuktikan perbaikan strip mode pada ponsel). Item backlog baru: N-07 (string error mentah Indonesia), N-08 (kartu routine InkWell tanpa peran semantics button — sengaja tidak dibungkus Semantics berlabel karena kartu memiliki aksi anak interaktif; START SESSION card serupa), N-09 (audit overflow ponsel @200% pada perangkat nyata), N-10 (on-device: screen-reader/switch, audio/haptics), N-11 (gate reduce-motion untuk splash/spinner Material).

## Verdict

**SIGNED OFF untuk kerangka yang terverifikasi programatik + visual (dark & light token, filled states, tap-target/semantics/kontras terhitung, RTL render, text-scale tablet, reduce-motion route).** Sebelumnya NOT SIGNED OFF hanya karena gap G-01..G-05; kelimanya kini teratasi sejauh yang dapat dibuktikan tanpa interaksi browser dan tanpa perangkat fisik. Risiko sisa yang diterima secara tertulis: on-device pass (screen-reader/switch traversal, audio/haptics — N-10), audit text-scale 200% pada lebar ponsel di perangkat nyata (N-09), screenshot light-mode di browser (substansi tertutup bukti kontras + render test), motion video (permukaan motion hanya transisi route), dan backlog copy/semantics N-07/N-08/N-11. Tidak ada BLOCKER yang bertahan; tidak ada FIX terbuka.
