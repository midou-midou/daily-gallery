-- Private media bucket. Objects are only reachable through the API.
insert into storage.buckets (id, name, public, file_size_limit)
values ('private-media', 'private-media', false, 20971520)
on conflict (id) do update set public = false;

-- No storage.objects policies for anon/authenticated: the API uses the
-- service role and never issues signed read URLs to clients.
drop policy if exists "private media read" on storage.objects;
drop policy if exists "private media write" on storage.objects;
