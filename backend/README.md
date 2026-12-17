# Nerofy Backend (Tahap 1)

Laravel + PostgreSQL. Hanya backend yang boleh memegang kunci payment gateway dan supplier (tahap 3 dan 4).

## Menjalankan lokal

### Opsi A: hanya Docker (tanpa PHP di komputer)
```bash
cd backend
docker compose up -d --build        # Postgres, Mailpit, dan API (build pertama beberapa menit)
docker compose logs -f api          # tunggu "Server running on [http://0.0.0.0:8000]"
curl http://localhost:8000/api/v1/health
curl http://localhost:8000/api/v1/catalog/games
```
- Email OTP masuk ke Mailpit: http://localhost:8025
- Akun staf: `docker compose exec api php artisan nerofy:admin saya@example.com --name="Nama Saya"`
- Uji refresh token otomatis: `ACCESS_TOKEN_TTL_MINUTES=1 docker compose up -d`
- Tes backend: `docker compose exec db createdb -U nerofy nerofy_test` (sekali), lalu `docker compose exec api php artisan test`
- Di Linux, file `vendor/` dan `.env` yang dibuat container dimiliki root; bila mengganggu: `sudo chown -R $USER backend`
- Hentikan: `docker compose down` (data tetap di volume `pgdata`; hapus dengan `down -v`)

### Opsi B: PHP 8.3 + Composer di komputer
```bash
cd backend
docker compose up -d db mailpit      # hanya Postgres dan Mailpit
bash setup.sh                        # skeleton Laravel (sekali), composer install, Sanctum, .env, APP_KEY
php artisan migrate
php artisan catalog:import           # membaca ../assets/catalog.json (idempoten)
php artisan serve --host=0.0.0.0     # http://localhost:8000/api/v1/health
php artisan test                     # butuh database nerofy_test (lihat phpunit.xml)
```
`setup.sh` membuat skeleton Laravel hanya jika `artisan` belum ada dan TIDAK menimpa file Nerofy (bootstrap/app.php, routes, config, migrasi users, dst).

### Menyambungkan app Flutter
- Emulator Android: `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1`
- HP fisik (satu Wi-Fi, port 8000 diizinkan firewall): ganti `10.0.2.2` dengan IP LAN komputer.
- Build rilis hanya HTTPS; HTTP hanya diizinkan di build debug.

## Endpoint (`/api/v1`)
| Metode | Path | Keterangan |
|---|---|---|
| GET | `/health` | status |
| POST | `/auth/otp/request` | `{email}` -> kirim kode 6 digit (202). Batas: per email dan per IP |
| POST | `/auth/otp/verify` | `{email, code, name?}`; `name` wajib pada login pertama (422 `name_required`, kode tetap berlaku) |
| POST | `/auth/refresh` | `{refresh_token}` -> pasangan token baru; token lama hangus (toleransi ulang 15 detik, lihat bawah) |
| POST | `/auth/logout` | (Bearer) cabut seluruh rantai token |
| GET/PATCH | `/me` | (Bearer) profil |
| GET | `/catalog/categories`, `/catalog/games?category=&q=&page=`, `/catalog/games/{slug}` | publik, ETag. Hanya game/produk aktif. `cost_price`, `margin_percent`, `supplier_sku` tidak pernah dikirim |

Format error: `{"error":{"code","message",...}}`. Kode penting: `validation_error`, `unauthenticated`, `rate_limited` (+`retry_after`), `otp_invalid`, `otp_expired`, `otp_locked`, `name_required`, `refresh_invalid`, `refresh_reused`, `mail_not_configured`, `mail_failed` (503).

## Order dan pembayaran (Tahap 3)
Semua pembayaran = **mock/sandbox**. `nerofy.live_payments` sengaja `false` sampai Tahap 4: tidak ada pesanan atau pembayaran nyata, dan di `APP_ENV=production` pembayaran mock ditolak.

| Metode | Path (`/api/v1`, Bearer kecuali webhook) | Keterangan |
|---|---|---|
| POST | `/orders` | Header `Idempotency-Key` wajib. Body: `sku`, `target_user_id`, `target_server_id`. Harga dan biaya dihitung server |
| GET | `/orders`, `/orders/{id}` | Riwayat dan status (app memoll `GET /orders/{id}`) |
| GET | `/orders/{id}/channels` | Channel aktif beserta biaya admin dan total untuk order ini |
| POST | `/orders/{id}/pay` | Body `{channel}`. Channel sama = pembayaran yang sama; channel lain membatalkan yang lama dan menghitung ulang biaya |
| GET | `/payment-channels` | Aturan biaya (`fee_flat`, `fee_percent`, `expiry_minutes`) |
| POST | `/webhooks/{provider}` | Publik; dijaga tanda tangan gateway (bukan token) |

**Status order:** `pending -> paid -> processing -> success | failed | expired | refunded` (tabel transisi: `OrderStateMachine`; setiap transisi tercatat di `order_events`). `failed -> refunded` dan penanda `needs_refund` disiapkan untuk refund otomatis di Tahap 4.
**Biaya admin** disimpan per channel di `payment_channels` (`fee_flat` awal Rp1.000, `fee_percent` 0). Masa berlaku: 60 menit untuk VA/QRIS/minimarket, 15 menit untuk e-wallet.
**Webhook:** tanda tangan, nominal harus sama, anti-duplikat (`payment_events` unik per `provider+event_key`), status diambil ulang dari gateway, galat sementara dibalas 503 agar gateway mengulang. Pembayaran yang masuk setelah order ditutup atau bonus pertama yang sudah diklaim = order tidak diproses dan ditandai `needs_refund`.
**Antrean/jadwal:** order `paid` diproses job `ProcessOrder` (supplier tiruan); `orders:expire` (tiap menit) dan `payments:reconcile` (tiap 5 menit) mengurus kedaluwarsa dan webhook yang hilang. Di Docker, service `worker` dan `scheduler` menjalankannya; dengan `php artisan serve` (Opsi B) antrean `sync` memprosesnya langsung.

### Menguji seluruh alur hanya dengan Mock
1. `docker compose up -d --build`, lalu app: login, pilih game, produk, isi ID, pilih metode. App menampilkan VA/QR palsu.
2. `docker compose exec api php artisan payments:simulate NRF-<id order> paid` (lewat jalur webhook yang sama dengan produksi). Dalam beberapa detik status berubah `paid -> processing -> success` dan app menampilkannya.
3. Skenario lain: `... expired` / `failed`; `--event=abc` dua kali = webhook duplikat; ID pemain berakhiran `0000` = supplier gagal (order `failed` + `needs_refund`), berakhiran `9999` = supplier macet (tetap `processing`).

### Memakai Midtrans sandbox (opsional)
Default tetap `PAYMENT_DRIVER=mock`. Untuk mencoba gateway sungguhan (SANDBOX, tanpa uang nyata), ikuti `../docs/MIDTRANS-SANDBOX.md`. Adapter menolak kunci selain `SB-Mid-server-...` dan URL non-sandbox, dan `live_payments` terkunci `false` sampai Tahap 4. Melewati langkah ini tidak memengaruhi apa pun: semua alur tetap bisa diuji dengan Mock dan `payments:simulate`.

## Keputusan penting
- **SKU stabil**: `slug-game:slug-nama` dibuat sekali. Importer mencocokkan lewat `import_key` dan TIDAK pernah menulis ulang `sku`, `supplier_sku`, harga, `cost_price`, `margin_percent`, status aktif, atau path gambar. `--update-meta` hanya memperbarui nama, deskripsi, regex ID, warna, kategori. Produk yang tidak ada lagi di `catalog.json` DINONAKTIFKAN (bukan dihapus, riwayat order tetap valid) dan tidak diaktifkan kembali otomatis bila muncul lagi; game yang hilang dari katalog juga dinonaktifkan.
- **`cost_price` = ESTIMASI** sampai Tahap 4. Nilai awalnya hanya `harga jual / (1 + margin)` dengan margin 7% dari prototype, BUKAN harga modal sebenarnya. Jangan dipakai untuk laporan laba atau keputusan harga sebelum sinkron supplier menimpanya (ditandai juga di komentar migrasi, model Product, dan CatalogImporter).
- **Token**: access token Sanctum berumur pendek (15 menit; tes menjaganya <= 30). Refresh token acak 64 karakter, disimpan sebagai sha256, berputar tiap dipakai. **Jendela toleransi 15 detik** (`REFRESH_GRACE_SECONDS`): memakai ulang token lama di dalam jendela mengembalikan hasil refresh yang SAMA (untuk jaringan putus/permintaan paralel; hasilnya disimpan terenkripsi beberapa detik lalu dikosongkan; tercatat `auth.refresh_replay`). Di luar jendela, itu dianggap pemakaian ulang: seluruh rantai dicabut dan dicatat `auth.refresh_reuse` di `audit_logs`. Konsekuensi: token lama yang bocor tetap bisa mendapat hasil yang sama selama 15 detik.
- **OTP**: HMAC dengan APP_KEY, berlaku 5 menit, maksimal 5 salah, kode baru membatalkan kode lama. **Kode tidak pernah ditulis ke log**: tidak ada di subjek email; di produksi, mailer `log`/`array` (termasuk di dalam `failover`/`roundrobin`) ditolak dengan 503 `mail_not_configured` sebelum kode dibuat; kegagalan kirim hanya mencatat jenis galat, bukan pesan/transkrip SMTP.
- **Game aktif awal**: 15 game di `config/catalog.php`; sisanya nonaktif sampai SKU supplier dipetakan.
- Uang disimpan sebagai bilangan bulat rupiah.

## Produksi
Salin `.env.production.example`. **Konfigurasi email wajib benar** (SMTP/SES/Resend + SPF/DKIM/DMARC) karena login memakai OTP email; saat `APP_ENV=production` dengan `MAIL_MAILER=log|array`, aplikasi mencatat log CRITICAL.
Jalankan `php artisan schedule:work` (atau cron `schedule:run`) untuk `nerofy:prune`.

## Belum ada (tahap berikutnya)
Order, pembayaran sungguhan, supplier sungguhan, panel admin web, login Google, FCM.
