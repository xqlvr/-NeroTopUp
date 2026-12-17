# Changelog backend
## Tahap 3
- Order (state machine, idempotensi, harga dan biaya di server), pembayaran (channel + biaya di DB, kontrak gateway, Mock), webhook aman, `payments:simulate`.
- `MidtransGateway` (sandbox saja, opsional) + `docs/MIDTRANS-SANDBOX.md`.
- Job pemrosesan order, kedaluwarsa dan rekonsiliasi terjadwal, worker/scheduler di docker-compose.

## Tahap 1
- CI Backend (Postgres), skema DB, importer katalog idempoten, API katalog ber-ETag.
- Auth OTP email, refresh token berputar, interface PaymentGateway/SupplierService + mock.
