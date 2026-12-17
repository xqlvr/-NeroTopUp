# Nerofy

Aplikasi top up game (Flutter, Android). Dua mode:

| Mode | Perintah | Perilaku |
|---|---|---|
| **DEMO** | `flutter run --dart-define=DEMO=true` | Semua lokal: katalog 208 game dari `assets/catalog.json`, login OTP palsu (kode `123456`), order/pembayaran/supplier **simulasi**, admin lokal. |
| **Server** | `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1` | Login OTP email sungguhan, token disimpan aman (Keystore), katalog dari API (ETag, cache, fallback offline). Order dan pembayaran lewat server (gateway **mock/sandbox**, bukan uang nyata); status diperbarui otomatis (polling). |

APK dari CI untuk push/PR selalu **DEMO**. APK terhubung backend: lihat bagian "Build APK".

## Persyaratan
Flutter stable (Dart >= 3.3), JDK 17, Android SDK. Backend: Docker (atau PHP 8.3 + Composer).

## Jalankan lokal
```bash
bash tools/setup_android.sh     # sekali: melengkapi Gradle (minSdk dinaikkan ke >= 23 untuk penyimpanan token aman)
flutter pub get
flutter run --dart-define=DEMO=true
```

### Mencoba app terhubung ke backend lokal
```bash
cd backend && docker compose up -d --build     # Postgres + Mailpit + API di :8000 (build pertama beberapa menit)
docker compose logs -f api                     # tunggu "Server running"
cd .. && flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1   # emulator Android
```
HP fisik: ganti `10.0.2.2` dengan IP LAN komputer (satu Wi-Fi, port 8000 dibuka). Kode OTP muncul di http://localhost:8025 (Mailpit).
Uji pembaruan token otomatis: `ACCESS_TOKEN_TTL_MINUTES=1 docker compose up -d`. Detail: `backend/README.md`.

### Mencoba order dan pembayaran (Mock)
Seluruh alur bisa diuji tanpa gateway sungguhan:
1. Backend jalan (`docker compose up -d --build` di `backend/`, termasuk `worker` dan `scheduler`) dan app terhubung seperti di atas.
2. Di app: login, pilih game, nominal, isi ID, **Lanjut ke Pembayaran**, pilih metode. Halaman bayar menampilkan VA/QR/deeplink palsu dan hitung mundur.
3. Di komputer backend: `docker compose exec api php artisan payments:simulate NRF-<id pesanan> paid` (perintahnya juga tertera di halaman bayar). Dalam beberapa detik status berubah `Dibayar -> Diproses -> Berhasil`.
4. Skenario lain: `... expired` atau `... failed`; ID pemain berakhiran `0000` = supplier gagal, `9999` = supplier macet; matikan jaringan saat menekan "Lanjut ke Pembayaran" lalu coba lagi (tidak ada pesanan ganda).
Tidak ada pesanan atau pembayaran nyata sebelum Tahap 4 (`live_payments` dikunci `false`).

### Pemeriksaan sebelum push
`python3 tools/check_imports.py` (nama proyek dan SDK harus punya impor yang benar, impor tak terpakai) dan `bash tools/secret_scan.sh` (kunci rahasia). Keduanya juga berjalan di CI. Kunci gateway hanya boleh di `backend/.env` (tidak masuk Git).

## Build APK
```bash
flutter build apk --release --dart-define=DEMO=true
flutter build apk --release --dart-define=API_BASE_URL=https://api.contoh.id/api/v1   # build rilis wajib HTTPS
```
Di GitHub: Actions → **Nerofy Android APK Builder** → *Run workflow* → isi `api_base_url` (HTTPS) atau kosongkan untuk DEMO.
Artifact: `nerofy-api-apk` atau `nerofy-demo-apk`. APK memakai debug signing (belum untuk distribusi; Tahap 7).

## Struktur
`lib/core` (config, API client, UI bersama) · `lib/data` (repository auth/katalog) · `lib/state` (session, katalog, providers) ·
`lib/demo` (mode DEMO) · `lib/features/*` (layar per fitur) · `backend/` (Laravel) · `docs/` · `tools/`.

## Dokumen
`APK_BUILD.md` · `PROJECT_STRUCTURE.md` · `FEATURES.md` · `DEMO_ACCOUNTS.md` · `CHANGELOG.md` · `docs/STAGING-HOSTING.md` · `backend/README.md`
