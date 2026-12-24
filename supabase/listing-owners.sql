-- Listing images, themes, and owner-only edits.
-- Supabase → SQL Editor → paste → Run.
-- Replaces every existing policy on community_ads.
-- Reading the directory and creating a listing still work.
-- Anonymous edits stop. Only the signed-in owner can update their row.

alter table public.community_ads
  add column if not exists image_url text,
  add column if not exists theme text default 'none',
  add column if not exists owner_id uuid references auth.users(id) on delete set null;

alter table public.community_ads drop constraint if exists community_ads_theme_check;
alter table public.community_ads
  add constraint community_ads_theme_check
  check (theme is null or theme in ('none', 'sparkles', 'zigzags'));

alter table public.community_ads drop constraint if exists community_ads_image_url_check;
alter table public.community_ads
  add constraint community_ads_image_url_check
  check (image_url is null or image_url ~* '^https://');

alter table public.community_ads enable row level security;

do $$
declare r record;
begin
  for r in
    select policyname from pg_policies
    where schemaname = 'public' and tablename = 'community_ads'
  loop
    execute format('drop policy %I on public.community_ads', r.policyname);
  end loop;
end $$;

create policy "public read listings"
  on public.community_ads for select
  to anon, authenticated
  using (true);

create policy "public insert listings"
  on public.community_ads for insert
  to anon, authenticated
  with check (
    coalesce(is_permanent, 0) = 0
    and coalesce(is_banned, 0) = 0
    and (owner_id is null or owner_id = auth.uid())
    and (theme is null or theme in ('none', 'sparkles', 'zigzags'))
    and (image_url is null or image_url ~* '^https://')
  );

create policy "owner updates own listing"
  on public.community_ads for update
  to authenticated
  using (owner_id = auth.uid())
  with check (
    owner_id = auth.uid()
    and coalesce(is_banned, 0) = 0
  );

revoke update, delete on table public.community_ads from anon, authenticated;
revoke insert on table public.community_ads from anon, authenticated;

grant select on table public.community_ads to anon, authenticated;

grant insert (
  id, name, url, description, category, language, content_rating, platform, image_url, theme, xlm_wallet
) on table public.community_ads to anon, authenticated;

grant insert (owner_id) on table public.community_ads to authenticated;

grant update (
  name, description, category, language, content_rating, platform, url, image_url, theme
) on table public.community_ads to authenticated;
