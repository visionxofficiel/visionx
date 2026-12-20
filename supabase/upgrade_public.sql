-- =============================================================================
-- VisionX - mise a niveau des pages publiques
-- =============================================================================
-- A executer dans Supabase > SQL Editor si la base VisionX existe deja
-- (etat applicatif et comptes Auth deja installes).
-- Installe uniquement : catalogue public des formations, demandes
-- d'inscription en ligne, registre public des brevets et verification.
-- Script idempotent.
-- =============================================================================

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
