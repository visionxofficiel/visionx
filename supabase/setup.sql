-- =============================================================================
-- VisionX — initialisation de la base Supabase
-- =============================================================================
-- À exécuter une seule fois dans le SQL Editor du tableau de bord Supabase.
-- Le script est idempotent : il peut être relancé sans recréer les tables.
--
-- Il installe :
--   1. la table d'état `public.visionx_state` (une ligne JSON par installation) ;
--   2. l'allowlist `public.visionx_members` des comptes autorisés ;
--   3. les politiques RLS (lecture/écriture réservées aux membres) ;
--   4. les cinq comptes Auth par défaut avec le mot de passe `visionx`.
--
-- IMPORTANT : les comptes existants ne sont pas modifiés. Si un compte existe
-- déjà avec un autre mot de passe, il conserve ce mot de passe.
-- =============================================================================

create extension if not exists pgcrypto with schema extensions;

-- -----------------------------------------------------------------------------
-- 1. Tables
-- -----------------------------------------------------------------------------
create table if not exists public.visionx_members (
  email text primary key,
  display_name text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.visionx_state (
  id text primary key,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by text not null default 'system'
);

-- -----------------------------------------------------------------------------
-- 2. Allowlist et fonction d'autorisation
-- -----------------------------------------------------------------------------
create or replace function public.visionx_is_member()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.visionx_members m
    where lower(m.email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;

revoke all on function public.visionx_is_member() from public;
revoke all on function public.visionx_is_member() from anon;
grant execute on function public.visionx_is_member() to authenticated;

-- -----------------------------------------------------------------------------
-- 3. Row Level Security
-- -----------------------------------------------------------------------------
alter table public.visionx_state enable row level security;
alter table public.visionx_members enable row level security;

drop policy if exists visionx_state_select on public.visionx_state;
create policy visionx_state_select
on public.visionx_state
for select
to authenticated
using (public.visionx_is_member());

drop policy if exists visionx_state_insert on public.visionx_state;
create policy visionx_state_insert
on public.visionx_state
for insert
to authenticated
with check (public.visionx_is_member());

drop policy if exists visionx_state_update on public.visionx_state;
create policy visionx_state_update
on public.visionx_state
for update
to authenticated
using (public.visionx_is_member())
with check (public.visionx_is_member());

revoke all on public.visionx_state from anon;
revoke all on public.visionx_members from anon;
grant select, insert, update on public.visionx_state to authenticated;

-- -----------------------------------------------------------------------------
-- 4. Comptes Auth par défaut (mot de passe : visionx)
-- -----------------------------------------------------------------------------
-- Les identifiants locaux de l'application (`dg`, `caisse`, etc.) sont mappés
-- vers les emails `<identifiant>@visionx.app`.
do $$
declare
  account record;
  account_id uuid;
begin
  for account in
    select *
    from (
      values
        ('dg', 'dg@visionx.app', 'Direction générale'),
        ('caisse', 'caisse@visionx.app', 'Caisse'),
        ('travaux', 'travaux@visionx.app', 'Travaux'),
        ('secretariat', 'secretariat@visionx.app', 'Secrétariat'),
        ('communication', 'communication@visionx.app', 'Communication')
    ) as t(username, email, display_name)
  loop
    select u.id
      into account_id
      from auth.users u
     where lower(u.email) = lower(account.email)
     limit 1;

    if account_id is null then
      account_id := gen_random_uuid();

      insert into auth.users (
        instance_id,
        id,
        aud,
        role,
        email,
        encrypted_password,
        email_confirmed_at,
        raw_app_meta_data,
        raw_user_meta_data,
        created_at,
        updated_at,
        confirmation_token,
        email_change,
        email_change_token_new,
        recovery_token
      )
      values (
        '00000000-0000-0000-0000-000000000000',
        account_id,
        'authenticated',
        'authenticated',
        account.email,
        extensions.crypt('visionx', extensions.gen_salt('bf')),
        now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        jsonb_build_object(
          'username', account.username,
          'display_name', account.display_name
        ),
        now(),
        now(),
        '',
        '',
        '',
        ''
      );
    else
      -- Ne pas réinitialiser un mot de passe déjà personnalisé.
      update auth.users
         set email_confirmed_at = coalesce(email_confirmed_at, now()),
             updated_at = now()
       where id = account_id;
    end if;

    if not exists (
      select 1
        from auth.identities i
       where i.user_id = account_id
         and i.provider = 'email'
    ) then
      insert into auth.identities (
        id,
        user_id,
        identity_data,
        provider,
        provider_id,
        last_sign_in_at,
        created_at,
        updated_at
      )
      values (
        gen_random_uuid(),
        account_id,
        jsonb_build_object('sub', account_id::text, 'email', account.email),
        'email',
        account_id::text,
        now(),
        now(),
        now()
      );
    end if;

    insert into public.visionx_members (email, display_name)
    values (account.email, account.display_name)
    on conflict (email) do update
      set display_name = excluded.display_name;
  end loop;
end
$$;

-- -----------------------------------------------------------------------------
-- 5. Vérification
-- -----------------------------------------------------------------------------
-- Cette requête doit renvoyer 5 comptes membres et 1 ligne d'état vide.
select
  (select count(*) from public.visionx_members) as membres,
  (select count(*) from public.visionx_state) as etats;

-- =============================================================================
-- Fin. Connectez-vous ensuite dans VisionX → Paramètres → Base de données
-- Supabase avec un email comme dg@visionx.app et le mot de passe `visionx`.
-- =============================================================================
