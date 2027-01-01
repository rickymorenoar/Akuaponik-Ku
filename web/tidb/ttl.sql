-- Jalankan di TiDB Cloud SQL Editor setelah `npm run db:migrate`
-- untuk mengaktifkan pembersihan otomatis data lebih dari 30 hari (TTL).

ALTER TABLE `readings`
  TTL = `recorded_at` + INTERVAL 30 DAY;

ALTER TABLE `logs`
  TTL = `created_at` + INTERVAL 30 DAY;
