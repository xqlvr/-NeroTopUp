# Nerofy Backend - Tahap 1 (revisi 2)

## Cara termudah (per langkah, dites di GitHub Actions)
1. Ekstrak ZIP di luar repo Nerofy. 2. Masuk ke root repo Nerofy, `git status` bersih.
3. `bash /path/ke/nerofy-backend-tahap1/apply-steps.sh` (atau `... apply-steps.sh 4` untuk lanjut dari langkah 4).
Skrip menerapkan 7 commit, push, lalu menunggu Anda memastikan "Backend CI" hijau. Bila merah: Ctrl+C dan kirim log.

Isi 7 commit: (1) CI + kerangka, (2) skema DB, (3) importer katalog, (4) API katalog, (5) login OTP,
(6) refresh token, (7) kontrak Payment/Supplier + dokumen. Daftar perubahan revisi ini: PERUBAHAN.md.

Alternatif: `snapshot/` berisi hasil akhir; salin ke root repo lalu `cd backend && bash setup.sh`.

## Catatan jujur
Kode ditulis tanpa PHP/Composer/internet di lingkungan pembuatnya, jadi BELUM pernah dijalankan.
CI GitHub adalah pengujian pertama. Kegagalan kecil (versi paket, gaya Pint) wajar; kirim lognya.
