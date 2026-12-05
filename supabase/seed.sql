-- Private media bucket. Objects are only reachable through the API; no public
-- policies are created on purpose.
insert into storage.buckets (id, name, public, file_size_limit)
values ('private-media', 'private-media', false, 20971520)
on conflict (id) do update set public = false, file_size_limit = 20971520;
