#!/usr/bin/env bash
# Khusus deploy Vercel (docs/deploy-vercel.md): menjalankan migrasi saat build production
# hanya bila DATABASE_ADMIN_URL diisi di setelan Environment Variables proyek Vercel.
# Tanpa variabel itu, migrasi tetap manual seperti ADR 0005 (`pnpm db:migrate`).
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "${VERCEL_ENV:-}" != "production" ]]; then
  echo "Lewati migrasi: bukan build production Vercel (VERCEL_ENV=${VERCEL_ENV:-kosong})."
  exit 0
fi
if [[ -z "${DATABASE_ADMIN_URL:-}" ]]; then
  echo "Lewati migrasi: DATABASE_ADMIN_URL kosong. Jalankan migrasi manual (pnpm db:migrate)."
  exit 0
fi

echo "Menjalankan migrasi database..."
node dist/database/migrate.cli.js
