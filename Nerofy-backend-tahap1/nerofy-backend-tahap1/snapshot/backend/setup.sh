#!/usr/bin/env bash
# Menyiapkan backend Laravel: membuat skeleton bila belum ada (tanpa menimpa file Nerofy),
# memasang dependency + Sanctum, menyalin .env, membuat APP_KEY.
set -euo pipefail
cd "$(dirname "$0")"
if [ ! -f artisan ]; then
  TMP="$(mktemp -d)"
  composer create-project laravel/laravel "$TMP/app" --no-install --no-scripts --no-interaction --prefer-dist
  cp -rn "$TMP/app/." .
  rm -rf "$TMP"
fi
composer install --no-interaction --prefer-dist
composer show laravel/sanctum >/dev/null 2>&1 || composer require laravel/sanctum --no-interaction
ls database/migrations 2>/dev/null | grep -q personal_access_tokens || \
  php artisan vendor:publish --provider="Laravel\Sanctum\SanctumServiceProvider" --tag=sanctum-migrations --no-interaction
[ -f .env ] || cp .env.example .env
grep -q '^APP_KEY=.\+' .env || php artisan key:generate --no-interaction
echo "Backend siap. Jalankan: php artisan migrate --seed && php artisan catalog:import && php artisan serve"
