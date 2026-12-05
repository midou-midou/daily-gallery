-- Invitations: one active generation per space.
create table if not exists invitations (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references spaces (id) on delete cascade,
  generation integer not null check (generation > 0),
  token_hash text not null,
  code_hash text not null,
  secret_ciphertext text not null,
  created_at timestamptz not null default now(),
  revoked_at timestamptz
);

create unique index if not exists invitations_active_generation_idx
  on invitations (space_id) where revoked_at is null;
create unique index if not exists invitations_code_hash_idx
  on invitations (code_hash) where revoked_at is null;

alter table invitations enable row level security;
revoke all on table invitations from anon, authenticated;
