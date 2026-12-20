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
--   4. les cinq comptes Auth par défaut avec le mot de passe `visionx` ;
--   5. le catalogue public des formations et les demandes d'inscription en ligne ;
--   6. le registre public des brevets et la fonction de vérification par code.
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

-- -----------------------------------------------------------------------------
-- 6. Catalogue public des formations (page publique du site)
-- -----------------------------------------------------------------------------
create table if not exists public.visionx_public_trainings (
  id text primary key,
  title text not null,
  category text not null default '',
  level text not null default '',
  trainer text not null default '',
  schedule text not null default '',
  start_date date,
  end_date date,
  fee numeric(12, 2) not null default 0,
  currency text not null default 'CDF',
  capacity integer not null default 20,
  description text not null default '',
  active boolean not null default true,
  updated_at timestamptz not null default now()
);

alter table public.visionx_public_trainings
  add column if not exists currency text not null default 'CDF';

alter table public.visionx_public_trainings enable row level security;

drop policy if exists visionx_public_trainings_read on public.visionx_public_trainings;
create policy visionx_public_trainings_read
on public.visionx_public_trainings
for select
to anon, authenticated
using (active = true);

drop policy if exists visionx_public_trainings_write on public.visionx_public_trainings;
create policy visionx_public_trainings_write
on public.visionx_public_trainings
for all
to authenticated
using (public.visionx_is_member())
with check (public.visionx_is_member());

revoke all on public.visionx_public_trainings from anon;
grant select on public.visionx_public_trainings to anon;
grant select, insert, update, delete on public.visionx_public_trainings to authenticated;

-- -----------------------------------------------------------------------------
-- 7. Demandes d'inscription envoyées depuis le site public
-- -----------------------------------------------------------------------------
create table if not exists public.visionx_registrations (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  training_id text,
  training_title text not null,
  student_name text not null,
  phone text not null default '',
  email text not null default '',
  birth_date date,
  birth_place text not null default '',
  gender text not null default '',
  address text not null default '',
  id_number text not null default '',
  photo_data text not null default '',
  message text not null default '',
  status text not null default 'nouveau',
  source text not null default 'site',
  processed_at timestamptz,
  processed_by text
);

alter table public.visionx_registrations
  add column if not exists photo_data text not null default '';

alter table public.visionx_registrations enable row level security;

-- Le public peut uniquement déposer une nouvelle demande, avec des champs
-- bornés. Les membres de l'équipe lisent et traitent les demandes.
drop policy if exists visionx_registrations_insert on public.visionx_registrations;
create policy visionx_registrations_insert
on public.visionx_registrations
for insert
to anon, authenticated
with check (
  status = 'nouveau'
  and source = 'site'
  and length(trim(student_name)) between 2 and 120
  and length(trim(training_title)) between 2 and 160
  and length(phone) <= 40
  and length(email) <= 160
  and length(message) <= 1000
  and length(address) <= 240
  and length(id_number) <= 80
  and photo_data like 'data:image/%'
  and length(photo_data) between 100 and 2000000
);

drop policy if exists visionx_registrations_member_read on public.visionx_registrations;
create policy visionx_registrations_member_read
on public.visionx_registrations
for select
to authenticated
using (public.visionx_is_member());

drop policy if exists visionx_registrations_member_update on public.visionx_registrations;
create policy visionx_registrations_member_update
on public.visionx_registrations
for update
to authenticated
using (public.visionx_is_member())
with check (public.visionx_is_member());

drop policy if exists visionx_registrations_member_delete on public.visionx_registrations;
create policy visionx_registrations_member_delete
on public.visionx_registrations
for delete
to authenticated
using (public.visionx_is_member());

revoke all on public.visionx_registrations from anon;
grant insert on public.visionx_registrations to anon;
grant select, insert, update, delete on public.visionx_registrations to authenticated;

-- -----------------------------------------------------------------------------
-- 8. Registre des brevets et vérification publique par code
-- -----------------------------------------------------------------------------
create table if not exists public.visionx_certificates (
  code text primary key,
  certificate_number text not null unique,
  student_name text not null,
  training_title text not null,
  certificate_title text not null default '',
  issued_at timestamptz not null,
  score numeric(5, 2),
  mention text not null default '',
  attendance_percent integer not null default 0,
  revoked boolean not null default false,
  revoked_reason text not null default '',
  published_at timestamptz not null default now(),
  published_by text not null default ''
);

alter table public.visionx_certificates enable row level security;

drop policy if exists visionx_certificates_member_all on public.visionx_certificates;
create policy visionx_certificates_member_all
on public.visionx_certificates
for all
to authenticated
using (public.visionx_is_member())
with check (public.visionx_is_member());

revoke all on public.visionx_certificates from anon;
grant select, insert, update, delete on public.visionx_certificates to authenticated;

-- Le public ne lit jamais la table : il appelle uniquement cette fonction,
-- qui ne renvoie que le brevet correspondant exactement au code saisi.
create or replace function public.visionx_verify_certificate(p_code text)
returns table (
  certificate_number text,
  student_name text,
  training_title text,
  certificate_title text,
  issued_at timestamptz,
  score numeric,
  mention text,
  attendance_percent integer,
  revoked boolean,
  revoked_reason text
)
language sql
stable
security definer
set search_path = public
as $$
  select
    c.certificate_number,
    c.student_name,
    c.training_title,
    c.certificate_title,
    c.issued_at,
    c.score,
    c.mention,
    c.attendance_percent,
    c.revoked,
    c.revoked_reason
  from public.visionx_certificates c
  where upper(c.code) = upper(trim(coalesce(p_code, '')))
    and length(trim(coalesce(p_code, ''))) between 6 and 24
  limit 1;
$$;

revoke all on function public.visionx_verify_certificate(text) from public;
grant execute on function public.visionx_verify_certificate(text) to anon, authenticated;

-- -----------------------------------------------------------------------------
-- 9. Vérification finale
-- -----------------------------------------------------------------------------
select
  (select count(*) from public.visionx_members) as membres,
  (select count(*) from public.visionx_state) as etats,
  (select count(*) from public.visionx_public_trainings) as formations_publiques,
  (select count(*) from public.visionx_registrations) as demandes,
  (select count(*) from public.visionx_certificates) as brevets;

-- =============================================================================
-- Fin. Connectez-vous ensuite dans VisionX → Paramètres → Base de données
-- Supabase avec un email comme dg@visionx.app et le mot de passe `visionx`.
-- =============================================================================
