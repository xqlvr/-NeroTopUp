# Struktur
- `lib/main.dart`, `lib/app.dart` — bootstrap, router (redirect saat sesi berakhir), tema
- `lib/core/` — `config.dart` (DEMO/API_BASE_URL), `errors.dart`, `format.dart`, `ui.dart`, `api/` (ApiClient, antrean refresh, TokenStore aman)
- `lib/domain/` — model (Game, Product, Order) dan SessionUser
- `lib/data/` — AuthRepository (API/Demo), CatalogRepository (API/Demo, ETag, cache, fallback), katalog bawaan
- `lib/state/` — SessionController, CatalogController, Deps (perakitan), providers Riverpod
- `lib/demo/` — status mode DEMO (order, pembayaran, admin lokal) dan MockSupplierService
- `lib/features/` — onboarding, auth, home, game, checkout, orders, profile, admin
- `assets/` — catalog.json (cadangan offline/DEMO), active_games.txt (game aktif, sinkron dengan backend), games/ (gambar)
- `backend/` — Laravel + PostgreSQL (lihat backend/README.md) · `docs/` · `tools/`
