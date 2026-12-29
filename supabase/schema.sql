-- Tunnel Phase 4 Schema (PostgreSQL + RLS + Realtime)
-- Run in Supabase Dashboard -> SQL Editor

create extension if not exists "pgcrypto";

-- 1. Operator Profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  display_name text not null,
  buddy_email text,
  strict_mode_default boolean not null default false,
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "Users manage own profile"
  on public.profiles
  for all
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- 2. Focus Sessions
create table if not exists public.focus_sessions (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  platform text not null,
  declared_intent text not null,
  planned_duration_seconds integer not null,
  elapsed_seconds integer not null default 0,
  drift_warnings_count integer not null default 0,
  strict_mode_enabled boolean not null default false,
  started_at timestamptz not null,
  ended_at timestamptz
);

alter table public.focus_sessions enable row level security;

create policy "Users manage own focus sessions"
  on public.focus_sessions
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- 3. Extracted Study Notes
create table if not exists public.study_notes (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  session_id uuid references public.focus_sessions(id) on delete set null,
  source_title text not null,
  source_url text not null,
  takeaways_markdown text not null,
  flashcards_json text not null default '[]',
  created_at timestamptz not null default now()
);

alter table public.study_notes enable row level security;

create policy "Users manage own study notes"
  on public.study_notes
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- 4. Strict Mode Buddy Key Requests (Realtime)
create table if not exists public.buddy_key_requests (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references auth.users(id) on delete cascade,
  requester_email text not null,
  buddy_email text not null,
  approval_code text not null,
  reason text not null default '',
  status text not null default 'pending' check (status in ('pending', 'approved', 'denied', 'expired')),
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

alter table public.buddy_key_requests enable row level security;

create policy "Requester creates and reads own buddy key requests"
  on public.buddy_key_requests
  for all
  using (auth.uid() = requester_id)
  with check (auth.uid() = requester_id);

create policy "Linked buddy reads and responds to incoming requests"
  on public.buddy_key_requests
  for select
  using (lower(buddy_email) = lower(coalesce(auth.jwt() ->> 'email', '')));

create policy "Linked buddy updates incoming request status"
  on public.buddy_key_requests
  for update
  using (lower(buddy_email) = lower(coalesce(auth.jwt() ->> 'email', '')))
  with check (lower(buddy_email) = lower(coalesce(auth.jwt() ->> 'email', '')));

-- Enable Supabase Realtime on buddy_key_requests
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'buddy_key_requests'
  ) then
    alter publication supabase_realtime add table public.buddy_key_requests;
  end if;
end $$;
