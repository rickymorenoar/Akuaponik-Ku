-- Jalankan setelah `npm run db:migrate` (atau di SQL Editor Supabase).
-- 1. Aktifkan Row Level Security di semua tabel tanpa policy publik
--    agar Data API Supabase tidak bisa membaca atau mengubah tabel langsung.
alter table devices enable row level security;
alter table readings enable row level security;
alter table commands enable row level security;
alter table schedules enable row level security;
alter table settings enable row level security;
alter table logs enable row level security;
alter table rate_limits enable row level security;

-- 2. Aktifkan pg_cron untuk pembersihan otomatis data sensor dan log > 30 hari.
create extension if not exists pg_cron schema extensions;

create or replace function public.cleanup_old_aquaponics_data()
returns void
language plpgsql
security definer
as $$
begin
  delete from public.readings
  where recorded_at < now() - interval '30 days';

  delete from public.logs
  where created_at < now() - interval '30 days';
end;
$$;

-- Jadwalkan pembersihan setiap hari pukul 00:00 UTC (07:00 WIB)
select cron.schedule(
  'akuaponik-cleanup-30d',
  '0 0 * * *',
  $$select public.cleanup_old_aquaponics_data();$$
);
