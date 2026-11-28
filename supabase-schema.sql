-- King Social Supabase setup
-- Run the entire script in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null default 'Member' check (char_length(nickname) between 1 and 30),
  bio text not null default '' check (char_length(bio) <= 180),
  interests text[] not null default '{}',
  avatar_url text,
  created_at timestamptz not null default now()
);
create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references auth.users(id) on delete cascade,
  addressee_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted')),
  created_at timestamptz not null default now(),
  unique(requester_id,addressee_id),
  check (requester_id <> addressee_id)
);
create table if not exists public.blocks (
  blocker_id uuid not null references auth.users(id) on delete cascade,
  blocked_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(blocker_id,blocked_id),
  check(blocker_id <> blocked_id)
);
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references auth.users(id) on delete cascade,
  receiver_id uuid not null references auth.users(id) on delete cascade,
  body text not null check(char_length(body) between 1 and 1000),
  created_at timestamptz not null default now(),
  check(sender_id <> receiver_id)
);
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reported_id uuid not null references auth.users(id) on delete cascade,
  reason text not null check(char_length(reason) between 1 and 500),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.blocks enable row level security;
alter table public.messages enable row level security;
alter table public.reports enable row level security;

drop policy if exists "Profiles visible to signed-in users" on public.profiles;
create policy "Profiles visible to signed-in users" on public.profiles for select to authenticated using (true);
drop policy if exists "Users create own profile" on public.profiles;
create policy "Users create own profile" on public.profiles for insert to authenticated with check (auth.uid()=id);
drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile" on public.profiles for update to authenticated using (auth.uid()=id) with check (auth.uid()=id);

drop policy if exists "Friendship participants can view" on public.friendships;
create policy "Friendship participants can view" on public.friendships for select to authenticated using (auth.uid()=requester_id or auth.uid()=addressee_id);
drop policy if exists "Send own friend request" on public.friendships;
create policy "Send own friend request" on public.friendships for insert to authenticated with check (auth.uid()=requester_id and status='pending' and not exists(select 1 from public.blocks b where (b.blocker_id=auth.uid() and b.blocked_id=addressee_id) or (b.blocker_id=addressee_id and b.blocked_id=auth.uid())));
drop policy if exists "Recipient accepts request" on public.friendships;
create policy "Recipient accepts request" on public.friendships for update to authenticated using (auth.uid()=addressee_id and status='pending') with check (auth.uid()=addressee_id and status='accepted');

drop policy if exists "Users view own blocks" on public.blocks;
create policy "Users view own blocks" on public.blocks for select to authenticated using (auth.uid()=blocker_id or auth.uid()=blocked_id);
drop policy if exists "Users block accounts" on public.blocks;
create policy "Users block accounts" on public.blocks for insert to authenticated with check (auth.uid()=blocker_id);
drop policy if exists "Users remove own blocks" on public.blocks;
create policy "Users remove own blocks" on public.blocks for delete to authenticated using (auth.uid()=blocker_id);

drop policy if exists "Friends can read messages" on public.messages;
create policy "Friends can read messages" on public.messages for select to authenticated using (
 (auth.uid()=sender_id or auth.uid()=receiver_id)
 and exists(select 1 from public.friendships f where f.status='accepted' and ((f.requester_id=sender_id and f.addressee_id=receiver_id) or (f.requester_id=receiver_id and f.addressee_id=sender_id)))
 and not exists(select 1 from public.blocks b where (b.blocker_id=sender_id and b.blocked_id=receiver_id) or (b.blocker_id=receiver_id and b.blocked_id=sender_id))
);
drop policy if exists "Friends can send messages" on public.messages;
create policy "Friends can send messages" on public.messages for insert to authenticated with check (
 auth.uid()=sender_id
 and exists(select 1 from public.friendships f where f.status='accepted' and ((f.requester_id=sender_id and f.addressee_id=receiver_id) or (f.requester_id=receiver_id and f.addressee_id=sender_id)))
 and not exists(select 1 from public.blocks b where (b.blocker_id=sender_id and b.blocked_id=receiver_id) or (b.blocker_id=receiver_id and b.blocked_id=sender_id))
);

drop policy if exists "Submit reports" on public.reports;
create policy "Submit reports" on public.reports for insert to authenticated with check (auth.uid()=reporter_id and reporter_id<>reported_id);
-- Reports are intentionally not readable by ordinary users.

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('avatars','avatars',true,3145728,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=true,file_size_limit=3145728,allowed_mime_types=array['image/jpeg','image/png','image/webp'];
drop policy if exists "Signed-in users upload own avatar" on storage.objects;
create policy "Signed-in users upload own avatar" on storage.objects for insert to authenticated with check(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "Signed-in users update own avatar" on storage.objects;
create policy "Signed-in users update own avatar" on storage.objects for update to authenticated using(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text) with check(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "Avatar images are public" on storage.objects;
create policy "Avatar images are public" on storage.objects for select to public using(bucket_id='avatars');

-- Enable Realtime for messages if it is not already enabled.
do $$ begin
  alter publication supabase_realtime add table public.messages;
exception when duplicate_object then null;
when undefined_object then null;
end $$;
