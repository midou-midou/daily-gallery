-- Upload attempts and 24h quota bookkeeping.
create table if not exists share_attempts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users (id),
  space_id uuid not null references spaces (id) on delete cascade,
  idempotency_key text not null check (char_length(idempotency_key) between 8 and 128),
  settings_revision integer not null,
  source_mode text not null check (source_mode in ('manual', 'automatic')),
  source_content_digest char(64) not null
    check (source_content_digest ~ '^[0-9a-f]{64}$'),
  status text not null default 'created'
    check (status in ('created', 'uploaded', 'published', 'cancelled', 'failed', 'expired')),
  object_key text,
  thumb_key text,
  expected_checksum text,
  width integer,
  height integer,
  byte_size bigint,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '1 hour',
  result_photo_id uuid references photos (id) on delete set null,
  unique (user_id, space_id, idempotency_key)
);

create index if not exists share_attempts_expiry_idx
  on share_attempts (expires_at) where status in ('created', 'uploaded');

alter table share_attempts enable row level security;
revoke all on table share_attempts from anon, authenticated;

alter table member_share_states
  add constraint member_share_states_digest_format
  check (last_content_digest is null or last_content_digest ~ '^[0-9a-f]{64}$');
