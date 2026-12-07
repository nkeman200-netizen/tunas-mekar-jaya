#!/usr/bin/env bash
set -euo pipefail

# Pastikan seluruh direktori writable & uploads ada dan dapat ditulis Apache (www-data)
# Catatan: jangan chown writable/secrets karena di-mount read-only (:ro)
for dir in \
  /var/www/html/writable/cache \
  /var/www/html/writable/logs \
  /var/www/html/writable/session \
  /var/www/html/writable/uploads \
  /var/www/html/writable/debugbar \
  /var/www/html/public/uploads \
  /var/www/html/public/uploads/products \
  /var/www/html/public/uploads/reviews; do
  mkdir -p "$dir"
  chown -R www-data:www-data "$dir"
done

# Jalankan migrasi database otomatis saat container API naik
if [ "${AUTO_MIGRATE:-true}" = "true" ]; then
  echo "[tmj-api] Menunggu koneksi database & menjalankan migrasi CI4..."
  for i in $(seq 1 15); do
    if php /var/www/html/spark migrate --all --no-interaction; then
      echo "[tmj-api] Migrasi selesai."
      break
    fi
    if [ "$i" -eq 15 ]; then
      echo "[tmj-api] Gagal menjalankan migrasi setelah 15 percobaan." >&2
      exit 1
    fi
    echo "[tmj-api] Database belum siap (percobaan $i/15), menunggu 2 detik..."
    sleep 2
  done
fi

exec "$@"
