-- ════════════════════════════════════════════════════════════════
-- Fitness Tracker · Historial de actividad física (Supabase)
-- Ejecutar en: Supabase Dashboard › SQL Editor
-- ════════════════════════════════════════════════════════════════

create table if not exists public.activity_sessions (
  id                uuid primary key default gen_random_uuid(),
  -- Dueño del registro: el usuario (anónimo) autenticado en Supabase
  user_id           uuid not null default auth.uid()
                    references auth.users (id) on delete cascade,
  title             text not null default '' check (char_length(title) <= 80),
  activity_type     text not null
                    check (activity_type in ('walking', 'running', 'mixed', 'other')),
  source            text not null default 'manual'
                    check (source in ('manual', 'steps', 'gps', 'monitor')),
  started_at        timestamptz not null,
  duration_seconds  integer not null check (duration_seconds >= 0),
  steps             integer not null default 0 check (steps >= 0),
  distance_meters   double precision not null default 0 check (distance_meters >= 0),
  calories          integer check (calories is null or calories >= 0),
  falls_detected    integer not null default 0 check (falls_detected >= 0),
  notes             text check (notes is null or char_length(notes) <= 500),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

comment on table public.activity_sessions is
  'Registro histórico de la actividad física realizada por el deportista';

create index if not exists activity_sessions_user_started_idx
  on public.activity_sessions (user_id, started_at desc);

-- updated_at automático en cada UPDATE
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists activity_sessions_set_updated_at on public.activity_sessions;
create trigger activity_sessions_set_updated_at
  before update on public.activity_sessions
  for each row execute function public.set_updated_at();

-- ─── Permisos de la API ───
-- Los proyectos nuevos de Supabase no dan acceso a las tablas por defecto:
-- solo el rol "authenticated" (incluye usuarios anónimos) puede usarla, y
-- las políticas RLS de abajo limitan cada fila a su dueño.
revoke all on public.activity_sessions from anon;
grant select, insert, update, delete on public.activity_sessions to authenticated;

-- ─── Row Level Security: cada deportista solo ve y edita lo suyo ───
alter table public.activity_sessions enable row level security;

drop policy if exists "select own sessions" on public.activity_sessions;
create policy "select own sessions" on public.activity_sessions
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "insert own sessions" on public.activity_sessions;
create policy "insert own sessions" on public.activity_sessions
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "update own sessions" on public.activity_sessions;
create policy "update own sessions" on public.activity_sessions
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "delete own sessions" on public.activity_sessions;
create policy "delete own sessions" on public.activity_sessions
  for delete to authenticated
  using ((select auth.uid()) = user_id);
