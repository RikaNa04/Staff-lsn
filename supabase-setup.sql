-- =====================================================================
--  Staff LSN : configuration de la base de données (Supabase)
--  À coller UNE SEULE FOIS dans Supabase > SQL Editor > New query > Run
-- =====================================================================

-- ---------- Comptes du staff ----------
create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  pseudo      text not null,
  status      text not null default 'pending',          -- pending | ok
  roles       text[] not null default '{modo}',
  is_admin    boolean not null default false,
  absent      boolean not null default false,
  last_seen   timestamptz,
  created_at  timestamptz not null default now()
);
create unique index if not exists profiles_pseudo_uq on public.profiles (lower(pseudo));
alter table public.profiles enable row level security;

-- ---------- Fonctions utilitaires (évitent les boucles de droits) ----------
create or replace function public.app_is_member() returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and status = 'ok')
$$;

create or replace function public.app_is_admin() returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and status = 'ok' and is_admin)
$$;

create or replace function public.app_has_role(r text) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.profiles
                 where id = auth.uid() and status = 'ok' and (is_admin or r = any(roles)))
$$;

-- ---------- Création automatique du profil à l'inscription ----------
-- Le tout premier compte créé devient Fondateur + Admin (validé d'office).
-- Tous les suivants sont "en attente" jusqu'à validation par un admin.
create or replace function public.app_handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare first_user boolean;
begin
  select not exists (select 1 from public.profiles) into first_user;
  insert into public.profiles (id, pseudo, status, roles, is_admin)
  values (
    new.id,
    left(coalesce(nullif(trim(new.raw_user_meta_data->>'pseudo'), ''), 'membre'), 40),
    case when first_user then 'ok' else 'pending' end,
    case when first_user then '{fondateur,admin}'::text[] else '{modo}'::text[] end,
    first_user
  );
  return new;
end $$;

drop trigger if exists app_on_auth_user_created on auth.users;
create trigger app_on_auth_user_created
  after insert on auth.users
  for each row execute function public.app_handle_new_user();

-- ---------- Droits sur les profils ----------
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles for select
  using (id = auth.uid() or public.app_is_member());

drop policy if exists profiles_update_admin on public.profiles;
create policy profiles_update_admin on public.profiles for update
  using (public.app_is_admin()) with check (public.app_is_admin());

-- ---------- Présence en ligne ----------
create or replace function public.app_heartbeat() returns void
language sql security definer set search_path = public as $$
  update public.profiles set last_seen = now() where id = auth.uid() and status = 'ok'
$$;

create or replace function public.app_offline() returns void
language sql security definer set search_path = public as $$
  update public.profiles set last_seen = null where id = auth.uid()
$$;

-- ---------- Suppression d'un membre / refus d'une demande (admin) ----------
create or replace function public.app_delete_member(member_id uuid) returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if not public.app_is_admin() then raise exception 'Réservé aux admins'; end if;
  if member_id = auth.uid() then raise exception 'Impossible de te supprimer toi-même'; end if;
  delete from auth.users where id = member_id;   -- supprime aussi le profil (cascade)
end $$;

-- ---------- Données partagées du staff ----------
create table if not exists public.shared (
  key        text primary key,
  data       jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.shared enable row level security;

drop policy if exists shared_select on public.shared;
create policy shared_select on public.shared for select using (public.app_is_member());

drop policy if exists shared_update on public.shared;
create policy shared_update on public.shared for update
  using (
    public.app_is_member() and (
      case key
        when 'ann'   then public.app_is_admin()
        when 'rules' then public.app_is_admin()
        when 'sanc'  then public.app_has_role('modo')
        when 'cand'  then public.app_has_role('recruteur')
        else true
      end)
  )
  with check (
    public.app_is_member() and (
      case key
        when 'ann'   then public.app_is_admin()
        when 'rules' then public.app_is_admin()
        when 'sanc'  then public.app_has_role('modo')
        when 'cand'  then public.app_has_role('recruteur')
        else true
      end)
  );

insert into public.shared (key, data) values
  ('tasks',  '[]'::jsonb),
  ('notes',  '{}'::jsonb),
  ('events', '[]'::jsonb),
  ('ann',    '[]'::jsonb),
  ('ideas',  '[]'::jsonb),
  ('rules',  '""'::jsonb),
  ('sanc',   '[]'::jsonb),
  ('cand',   '[]'::jsonb)
on conflict (key) do nothing;

-- ---------- Sécurité : droits d'exécution des fonctions ----------
revoke execute on function public.app_is_member() from public, anon;
revoke execute on function public.app_is_admin() from public, anon;
revoke execute on function public.app_has_role(text) from public, anon;
revoke execute on function public.app_heartbeat() from public, anon;
revoke execute on function public.app_offline() from public, anon;
revoke execute on function public.app_delete_member(uuid) from public, anon;
revoke execute on function public.app_handle_new_user() from public, anon, authenticated;
grant execute on function public.app_is_member() to authenticated;
grant execute on function public.app_is_admin() to authenticated;
grant execute on function public.app_has_role(text) to authenticated;
grant execute on function public.app_heartbeat() to authenticated;
grant execute on function public.app_offline() to authenticated;
grant execute on function public.app_delete_member(uuid) to authenticated;
