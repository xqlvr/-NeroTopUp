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
