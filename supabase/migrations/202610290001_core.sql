-- Core identity, spaces and sharing state.
create extension if not exists pgcrypto;

create table if not exists users (
  id uuid primary key,
  display_name text not null check (char_length(btrim(display_name)) between 1 and 80),
  created_at timestamptz not null default now()
);

create table if not exists spaces (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 1 and 80),
  owner_id uuid not null references users (id),
  created_at timestamptz not null default now()
);

create table if not exists memberships (
  space_id uuid not null references spaces (id) on delete cascade,
  user_id uuid not null references users (id),
  role text not null check (role in ('owner', 'member')),
  status text not null check (status in ('active', 'left')),
  joined_at timestamptz not null default now(),
  left_at timestamptz,
  primary key (space_id, user_id)
);

create index if not exists memberships_user_active_idx
  on memberships (user_id, space_id) where status = 'active';

create table if not exists member_share_states (
  space_id uuid not null references spaces (id) on delete cascade,
  user_id uuid not null references users (id),
  mode text not null default 'manual' check (mode in ('manual', 'automatic')),
  paused boolean not null default false,
  auto_location boolean not null default false,
  revision integer not null default 1 check (revision > 0),
  last_published_at timestamptz,
  last_source_fingerprint text,
  last_content_digest char(64),
  last_error text,
  primary key (space_id, user_id)
);

-- Supabase exposes the public schema over PostgREST; deny direct table access
-- by default. The API connects with the service role.
alter table users enable row level security;
alter table spaces enable row level security;
alter table memberships enable row level security;
alter table member_share_states enable row level security;

revoke all on table users, spaces, memberships, member_share_states from anon, authenticated;
