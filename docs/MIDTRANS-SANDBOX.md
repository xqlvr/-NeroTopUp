# Midtrans sandbox (opsional, Tahap 3 langkah 7)

Default proyek adalah `PAYMENT_DRIVER=mock`. Langkah ini hanya perlu bila Anda ingin menguji gateway sungguhan di **SANDBOX**
(tanpa uang nyata). Melewatinya tidak memengaruhi fitur lain.

## Menyiapkan
1. Daftar akun Midtrans (lingkungan Sandbox otomatis tersedia). Di dashboard pilih **Sandbox**, lalu *Settings -> Access Keys*.
2. Isi `backend/.env` (file ini di-ignore Git; **jangan** menaruh kunci di file lain, di chat, atau di issue):
   ```
   PAYMENT_DRIVER=midtrans
   MIDTRANS_SERVER_KEY=<isi dari dashboard sandbox, diawali SB-Mid-server->
   MIDTRANS_SIGNATURE_SECRET=<isi dari dashboard: Signature Secret Key>
   ```
   Sejak 28 Oktober 2026 tanda tangan webhook memakai *Signature Secret Key*. Bila kosong, backend memakai Server Key.
   Kunci yang pernah terpapar harus diputar ulang (regenerate) di dashboard.
3. Backend harus bisa dijangkau dari internet lewat HTTPS, mis. `cloudflared tunnel --url http://localhost:8000`
   (lihat `STAGING-HOSTING.md`). URL tunnel berubah tiap dijalankan.
4. Dashboard sandbox -> *Settings -> Configuration* -> **Payment Notification URL**: `https://<tunnel>/api/v1/webhooks/midtrans`.
5. Aktifkan channel yang ingin diuji di akun Midtrans. Channel yang tidak aktif di akun akan gagal saat dipilih (app menampilkan
   "Gateway pembayaran sedang bermasalah"). Nonaktifkan di database bila perlu:
   `UPDATE payment_channels SET is_active = false WHERE code = 'bri_va';`
   DANA dan OVO belum didukung adapter (nonaktif sejak awal).
6. Restart backend (`docker compose up -d`). Di app pilih metode, lalu bayar memakai **simulator pembayaran sandbox** Midtrans
   (menu Simulator di dokumentasi/dashboard). Status berubah otomatis lewat webhook, atau lewat rekonsiliasi (maksimal 5 menit)
   bila webhook tidak sampai.
7. Kembali ke tiruan: `PAYMENT_DRIVER=mock`.

## Pengaman bawaan
- Hanya Server Key `SB-Mid-server-...` dan base URL sandbox yang diterima. `live_payments` terkunci `false`.
  Pembayaran produksi baru dapat diaktifkan di Tahap 4 (dengan perubahan kode dan tinjauan).
- Webhook: SHA512(`order_id + status_code + gross_amount + secret`) dibandingkan waktu-konstan, nominal harus sama dengan
  pembayaran kita, status diambil ulang dari API Midtrans (payload tidak dipercaya mentah), dan duplikat diabaikan.
- Pemindai rahasia (`tools/secret_scan.sh`) berjalan di CI dan sebelum commit oleh `apply-steps.sh`.

## Yang tidak bisa diuji di sandbox
Persetujuan akun produksi untuk bisnis top up game, dan perbedaan channel antara akun perorangan dan badan usaha. Tanyakan ke
Midtrans sejak awal. Bila ditolak, adapter ditukar tanpa mengubah sisa sistem: buat kelas yang mengimplementasikan
`App\Contracts\PaymentGateway` (mis. Tripay/Xendit/Duitku), tambahkan satu baris di `AppServiceProvider`, dan set `PAYMENT_DRIVER`.

## Pemecahan masalah
| Gejala | Kemungkinan penyebab |
|---|---|
| Webhook 401 `invalid_signature` | `MIDTRANS_SIGNATURE_SECRET` salah/kosong padahal akun memakai secret terpisah; body diubah proxy |
| Pilih metode: 502 `gateway_error` | Server Key salah, channel belum aktif di akun, atau Midtrans tidak terjangkau. Log hanya mencatat jenis galat; cek dashboard |
| Status tidak berubah setelah bayar | Tunnel mati atau Notification URL salah; `payments:reconcile` menyusul dalam 5 menit |
| Server menolak start | Server Key bukan sandbox, atau `MIDTRANS_BASE_URL` bukan sandbox (sengaja) |
