# Changelog
## 1.0.0
- Rilis pertama prototype Nerofy.

## 1.1.0
- Katalog 208 game (MOBA, Battle Royale, FPS, RPG, Strategi, Kasual, Kartu, Olahraga, Voucher), 3.000+ nominal.
- Gambar bawaan lokal (assets/games/<id>.png), mudah diganti.
- Bonus Top Up Pertama (2x, sekali per ID), Pass & Membership (Starlight, Weekly Diamond Pass, Welkin Moon, dll).
- Katalog & pencarian dengan daftar lazy; katalog dibuat oleh tools/gen_catalog.py.

## 1.3.0 (Tahap 3: order dan pembayaran)
- Backend: order (state machine, idempotensi, harga dan biaya di server), pembayaran + webhook aman, `payments:simulate`, job pemrosesan, kedaluwarsa/rekonsiliasi terjadwal.
- App: checkout, metode bayar (biaya per channel dari server), halaman bayar (VA/QR/deeplink, hitung mundur), polling status, riwayat dan detail dari server.
- Opsional: adapter Midtrans sandbox (`PAYMENT_DRIVER=midtrans`), lihat `docs/MIDTRANS-SANDBOX.md`.
- `tools/check_imports.py` (nama proyek dan SDK) dan `tools/secret_scan.sh`, dijalankan di CI. Perbaikan impor di `main.dart` dan `app.dart`.

## 1.2.0 (Tahap 2: app terhubung ke backend)
- `screens.dart`/`data.dart` dipecah per fitur (`lib/features/*`, `lib/domain`, `lib/demo`).
- Lapisan API (dio): antrean refresh tunggal, token di `flutter_secure_storage`, galat bertipe.
- Login OTP email (email, kode, nama pada login pertama); sesi dipulihkan saat start; sesi berakhir mengalihkan ke login.
- Katalog dari API (ETag, cache, fallback `catalog.json` untuk game aktif) dan produk dimuat per game dengan SKU stabil.
- Mode DEMO via `--dart-define=DEMO=true`; build non-DEMO menonaktifkan order dan menyembunyikan admin lokal.
- Workflow APK: input `api_base_url` (HTTPS); docker-compose backend memiliki service `api`; catatan hosting staging di `docs/`.
