# Build APK
Workflow: `.github/workflows/build-apk.yml` (push/PR ke main + manual).

- **push / PR:** APK DEMO (`--dart-define=DEMO=true`), artifact `nerofy-demo-apk`.
- **Run workflow (manual):** isi `api_base_url` (wajib `https://`, divalidasi) untuk APK yang terhubung ke backend
  (`--dart-define=API_BASE_URL=...`), artifact `nerofy-api-apk`. Kosongkan untuk DEMO.

Langkah CI: checkout, tentukan mode, Java 17, Flutter stable, scaffold Gradle (`flutter create` ke folder sementara, file Nerofy
tidak ditimpa, applicationId `com.nerofy.app`, minSdk >= 23), `pub get`, `analyze --no-fatal-infos`, `test`, `build apk --release`, upload.
APK memakai debug signing bawaan Flutter (belum untuk distribusi). Tidak ada secret di repo.
