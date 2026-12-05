-- Photos, expiry and deletion jobs.
create table if not exists photos (
  id uuid primary key default gen_random_uuid(),
  space_id uuid not null references spaces (id) on delete cascade,
  author_id uuid not null references users (id),
  mode text not null check (mode in ('manual', 'automatic')),
  storage_key text not null,
  thumb_key text not null,
  width integer not null check (width > 0),
  height integer not null check (height > 0),
  bytes bigint not null check (bytes > 0),
  published_at timestamptz not null,
  expires_at timestamptz not null,
  location_lat double precision,
  location_lng double precision,
  location_source text check (location_source in ('capture', 'manual')),
  version integer not null default 1 check (version > 0),
  constraint photos_expiry_exact check (expires_at = published_at + interval '168 hours'),
  constraint photos_location_pair check ((location_lat is null) = (location_lng is null)),
  constraint photos_location_source check ((location_lat is null) = (location_source is null)),
  constraint photos_lat_range check (location_lat between -90 and 90),
  constraint photos_lng_range check (location_lng between -180 and 180)
);

create index if not exists photos_space_feed_idx
  on photos (space_id, published_at desc, id desc);
create index if not exists photos_expiry_idx on photos (expires_at);
create index if not exists photos_space_location_idx
  on photos (space_id, location_lat, location_lng) where location_lat is not null;

create table if not exists deletion_jobs (
  id uuid primary key default gen_random_uuid(),
  photo_id uuid references photos (id) on delete set null,
  object_keys text[] not null check (array_length(object_keys, 1) >= 1),
  eligible_at timestamptz not null,
  attempts integer not null default 0,
  status text not null default 'pending' check (status in ('pending', 'running', 'done')),
  last_error text,
  created_at timestamptz not null default now()
);

create index if not exists deletion_jobs_due_idx
  on deletion_jobs (eligible_at) where status = 'pending';

alter table photos enable row level security;
alter table deletion_jobs enable row level security;
revoke all on table photos, deletion_jobs from anon, authenticated;
