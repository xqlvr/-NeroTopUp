# Akun demo (hanya build `--dart-define=DEMO=true`)
Login memakai OTP. Di mode DEMO kode verifikasi **selalu `123456`**.

| Peran | Email |
|---|---|
| Pengguna | user@nerofy.demo |
| Admin (lokal) | admin@nerofy.demo |

Email lain: login pertama meminta nama, lalu akun disimpan lokal di perangkat. Build non-DEMO tidak punya akun tertanam;
login memakai email sungguhan dan kode dari backend.
