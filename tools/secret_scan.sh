#!/usr/bin/env bash
# Memindai kunci rahasia agar tidak masuk Git.
#   bash tools/secret_scan.sh            -> semua file yang dilacak git (dipakai CI)
#   bash tools/secret_scan.sh --staged   -> hanya baris yang akan di-commit
# Beri komentar "secret-scan:allow" pada baris yang sengaja berisi contoh palsu. Gunakan placeholder seperti <isi-dari-dashboard>.
set -uo pipefail
PATTERNS='SB-Mid-server-[A-Za-z0-9_-]{8,}|Mid-server-[A-Za-z0-9_-]{8,}|SB-Mid-client-[A-Za-z0-9_-]{8,}|Mid-client-[A-Za-z0-9_-]{8,}|-----BEGIN ([A-Z]+ )?PRIVATE KEY-----|AKIA[0-9A-Z]{16}|xnd_(development|production)_[A-Za-z0-9]{10,}|sk_(live|test)_[A-Za-z0-9]{16,}|AIza[0-9A-Za-z_-]{35}|gh[pousr]_[A-Za-z0-9]{30,}'
found=0
if [ "${1:-}" = "--staged" ]; then
  hits=$(git diff --cached -U0 --no-color | grep -E '^\+[^+]' | grep -E "$PATTERNS" | grep -v 'secret-scan:allow' || true)
  files=$(git diff --cached --name-only | grep -E '(^|/)\.env($|\.)' | grep -vE '\.env\.(example|production\.example)$' || true)
else
  hits=$(git ls-files -z | xargs -0 grep -nIE "$PATTERNS" 2>/dev/null | grep -v 'tools/secret_scan.sh' | grep -v 'secret-scan:allow' || true)
  files=$(git ls-files | grep -E '(^|/)\.env($|\.)' | grep -vE '\.env\.(example|production\.example)$' || true)
fi
if [ -n "$hits" ]; then echo "GALAT: pola kunci rahasia ditemukan:"; echo "$hits" | sed -E 's/(.{0,60}).*/\1.../'; found=1; fi
if [ -n "$files" ]; then echo "GALAT: file .env tidak boleh masuk Git:"; echo "$files"; found=1; fi
[ "$found" -eq 0 ] && echo "secret_scan: bersih"
exit "$found"
