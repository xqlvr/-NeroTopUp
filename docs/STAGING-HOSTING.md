# Opsi hosting staging untuk backend Nerofy

Catatan, bukan keputusan. Penawaran gratis dan harga berubah cepat: **cek halaman harga masing-masing sebelum memilih**
(ringkasan di bawah berdasarkan pencarian per Desember 2026).

## Yang dibutuhkan backend
PHP 8.3 (ekstensi `pdo_pgsql`, `intl`, `zip`), PostgreSQL, **HTTPS** (app rilis menolak HTTP), variabel lingkungan
(`APP_KEY`, `DB_*`, `MAIL_*`), kemampuan menjalankan `php artisan migrate --force` dan `php artisan catalog:import`,
dan **email transaksional sungguhan** (login memakai OTP email). Di `APP_ENV=production` backend menolak mailer `log`/`array`.

## Opsi
| Opsi | Biaya (perkiraan) | Cocok untuk | Catatan |
|---|---|---|---|
| **A. Komputer sendiri + tunnel** (`docker compose up` + Cloudflare Tunnel / ngrok) | Gratis | Mencoba APK di HP sekarang | URL HTTPS acak berubah tiap dijalankan; komputer harus menyala; jangan untuk data nyata. Contoh: `cloudflared tunnel --url http://localhost:8000` lalu pakai `https://<acak>.trycloudflare.com/api/v1` sebagai `api_base_url` |
| **B. PaaS berbasis Docker** (Render, Railway, Fly.io) | Gratis terbatas atau mulai sekitar USD 5-10/bln | Staging bersama tim | Render: layanan web gratis tidur saat sepi dan Postgres gratisnya dibatasi masa aktif. Railway: kredit uji coba lalu berbayar kecil. Fly.io: umumnya tanpa tier gratis untuk akun baru, tagihan per pemakaian |
| **C. Laravel Cloud** | Berbayar (mulai kecil + pemakaian) | Tim yang ingin minim ops | Dibuat khusus untuk Laravel; cek harga dan region |
| **D. VPS kecil** (Hetzner, DigitalOcean, atau penyedia lokal Indonesia) | Sekitar USD 4-10/bln | Staging 24 jam; jalur menuju produksi | Docker + Caddy (HTTPS otomatis). Anda mengurus patch OS dan backup |
| **E. Postgres terkelola gratis** (Neon, Supabase) | Gratis terbatas | Database staging | Neon: kapasitas kecil dan berhenti saat sepi (permintaan pertama lambat). Supabase: proyek gratis dijeda bila lama tidak aktif. Jangan untuk produksi tanpa membaca batasnya |

## Saran
- **Tahap 2 sampai 3:** opsi A cukup (backend lokal, tunnel HTTPS, build APK dengan `api_base_url`).
- **Staging bersama:** VPS kecil (D) atau PaaS berbayar termurah (B). Pasang Postgres dengan backup.
- **Produksi (Tahap 7):** VPS/PaaS berbayar + Postgres terkelola berbackup, email transaksional ber-SPF/DKIM/DMARC.

## Konfigurasi minimal (semua opsi)
```
APP_ENV=production   APP_DEBUG=false   APP_KEY=<php artisan key:generate --show>
APP_URL=https://api.contoh.id
TRUSTED_PROXIES=*    # hanya bila app hanya bisa dijangkau lewat proxy/load balancer tepercaya
DB_CONNECTION=pgsql  DB_HOST=... DB_DATABASE=... DB_USERNAME=... DB_PASSWORD=...
MAIL_MAILER=smtp     MAIL_HOST=... MAIL_PORT=587 MAIL_USERNAME=... MAIL_PASSWORD=... MAIL_FROM_ADDRESS=...
```
Perintah rilis: `php artisan migrate --force && php artisan catalog:import`. Jadwalkan `php artisan schedule:run` tiap menit (pembersihan OTP/token).
Lihat `backend/.env.production.example`.

## Membangun APK yang terhubung ke staging
GitHub → Actions → "Nerofy Android APK Builder" → Run workflow → isi `api_base_url` (HTTPS), contoh `https://api.contoh.id/api/v1`.
Kosongkan untuk APK DEMO. Hasilnya artifact `nerofy-api-apk` (atau `nerofy-demo-apk`).

> `backend/Dockerfile.dev` hanya untuk pengembangan. Image produksi disiapkan di Tahap 7.
