# Perubahan dibanding ZIP sebelumnya

```
M	.github/workflows/backend-ci.yml
M	backend/README.md
M	backend/app/Console/Commands/NerofyPrune.php
M	backend/app/Http/Controllers/Api/AuthController.php
M	backend/app/Mail/OtpMail.php
M	backend/app/Models/Product.php
M	backend/app/Models/RefreshToken.php
M	backend/app/Services/CatalogImporter.php
M	backend/app/Services/OtpService.php
M	backend/app/Services/TokenService.php
M	backend/config/catalog.php
M	backend/config/nerofy.php
M	backend/database/migrations/2026_12_08_000010_create_auth_tables.php
M	backend/database/migrations/2026_12_08_000020_create_catalog_tables.php
M	backend/tests/Feature/CatalogImportTest.php
M	backend/tests/Feature/ContractsAndCommandsTest.php
M	backend/tests/Feature/OtpAuthTest.php
M	backend/tests/Feature/RefreshTokenTest.php
```

Ringkasan: (1) jendela toleransi refresh 15 dtk, (2) importer menonaktifkan, (3) cost_price = ESTIMASI, (4) CI bootstrap + access token pendek, (5) OTP tidak masuk log. Ditambah perbaikan titik koma di OtpMail.
