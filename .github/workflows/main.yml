#!/usr/bin/env bash
# Jalankan dari ROOT repo Nerofy (yang berisi pubspec.yaml dan assets/catalog.json), working tree bersih.
# Menerapkan 7 commit Tahap 1 satu per satu, push ke feature/backend-foundation, dan berhenti menunggu
# workflow "Backend CI" hijau sebelum lanjut.
#   bash apply-steps.sh        # mulai dari langkah 1
#   bash apply-steps.sh 4      # lanjut dari langkah 4 (mis. setelah memperbaiki yang merah)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
START="${1:-1}"
BRANCH=feature/backend-foundation

[ -f pubspec.yaml ] && [ -f assets/catalog.json ] || { echo "Jalankan dari root repo Nerofy (pubspec.yaml dan assets/catalog.json harus ada)."; exit 1; }
git diff --quiet && git diff --cached --quiet || { echo "Working tree harus bersih."; exit 1; }
git remote get-url origin >/dev/null 2>&1 || { echo "Remote 'origin' belum diatur."; exit 1; }
git config user.name >/dev/null && git config user.email >/dev/null || { echo "Atur git user.name dan user.email dulu."; exit 1; }

if [ "$START" = "1" ]; then git checkout -b "$BRANCH"; else git checkout "$BRANCH"; fi

n=0
for p in "$HERE"/patches/*.patch; do
  n=$((n+1)); [ "$n" -lt "$START" ] && continue
  echo; echo "=== Langkah $n: $(basename "$p")"
  git am --3way "$p" || { echo "git am gagal. Jalankan 'git am --abort' lalu periksa."; exit 1; }
  git push -u origin "$BRANCH"
  echo "Buka tab Actions > 'Backend CI' dan tunggu hasilnya."
  read -r -p "Hijau? Enter = lanjut, Ctrl+C = berhenti (kirim log ke Claude). " _
done
echo "Selesai. Buat Pull Request $BRANCH -> main."
