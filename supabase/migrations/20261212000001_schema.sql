-- =====================================================================
-- PUN Docente · Esquema base de la beta
-- Principios:
--   * RLS activado en TODAS las tablas de public.
--   * El cliente nunca lee la alternativa correcta antes de responder:
--     el banco (items/item_options) solo es legible por el staff; los
--     docentes lo ven a través de funciones security definer.
--   * Los puntajes y los intentos solo se escriben desde funciones SQL.
-- =====================================================================

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

-- Esquema privado para utilidades que no deben exponerse por la API
create schema if not exists private;
revoke all on schema private from public;

-- ---------------------------------------------------------------------
-- Tipos
-- ---------------------------------------------------------------------
create type public.item_status as enum ('draft', 'in_review', 'published', 'retired');
create type public.session_kind as enum ('diagnostic', 'practice', 'review', 'mock');
create type public.session_status as enum ('active', 'finished', 'abandoned');
create type public.staff_role as enum ('admin', 'reviewer');
create type public.section_scope as enum ('common', 'specialty');

-- ---------------------------------------------------------------------
-- Catálogo (programas configurables en datos)
-- ---------------------------------------------------------------------
create table public.programs (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9-]{2,60}$'),
  name text not null check (char_length(name) between 2 and 200),
  description text,
  max_score numeric(6,2) not null check (max_score > 0),
  pass_score numeric(6,2) not null check (pass_score >= 0),
  default_exam_date date,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  check (pass_score <= max_score)
);

create table public.program_sections (
  id uuid primary key default gen_random_uuid(),
  program_id uuid not null references public.programs(id) on delete cascade,
  slug text not null check (slug ~ '^[a-z0-9-]{2,60}$'),
  name text not null,
  scope public.section_scope not null,
  question_count int not null check (question_count > 0),
  points_per_question numeric(5,2) not null check (points_per_question > 0),
  ord int not null default 0,
  unique (program_id, slug)
);

create table public.specialties (
  id uuid primary key default gen_random_uuid(),
  program_id uuid not null references public.programs(id) on delete cascade,
  slug text not null check (slug ~ '^[a-z0-9-]{2,80}$'),
  name text not null,
  level text,
  is_active boolean not null default true,
  unique (program_id, slug)
);

create table public.topics (
  id uuid primary key default gen_random_uuid(),
  program_id uuid not null references public.programs(id) on delete cascade,
  section_id uuid not null references public.program_sections(id) on delete cascade,
  specialty_id uuid references public.specialties(id) on delete cascade, -- null = común a todas
  parent_id uuid references public.topics(id) on delete cascade,
  name text not null check (char_length(name) between 2 and 200),
  weight numeric(6,3) not null default 1 check (weight > 0),
  ord int not null default 0
);
create index on public.topics (section_id);
create index on public.topics (specialty_id);

-- ---------------------------------------------------------------------
-- Contenido
-- ---------------------------------------------------------------------
create table public.sources (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  publisher text not null default 'MINEDU',
  url text check (url is null or url ~ '^https://'),
  published_on date,
  license_note text,
  created_at timestamptz not null default now()
);

create table public.items (
  id uuid primary key default gen_random_uuid(),
  program_id uuid not null references public.programs(id) on delete cascade,
  section_id uuid not null references public.program_sections(id),
  specialty_id uuid references public.specialties(id),
  topic_id uuid references public.topics(id),
  context text check (char_length(context) <= 6000),         -- caso o texto base
  stem text not null check (char_length(stem) between 5 and 2000),
  difficulty smallint not null default 2 check (difficulty between 1 and 3),
  status public.item_status not null default 'draft',
  source_id uuid references public.sources(id),
  source_ref text check (char_length(source_ref) <= 500),    -- p. ej. "CNEB, p. 45"
  created_by uuid references auth.users(id) on delete set null,
  reviewed_by uuid references auth.users(id) on delete set null,
  published_at timestamptz,
  version int not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.items (program_id, section_id, status);
create index on public.items (specialty_id);

create table public.item_options (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references public.items(id) on delete cascade,
  label char(1) not null check (label in ('A','B','C','D')),
  body text not null check (char_length(body) between 1 and 1500),
  is_correct boolean not null default false,
  explanation text check (char_length(explanation) <= 3000),
  error_type text check (char_length(error_type) <= 200),
  unique (item_id, label)
);
-- Exactamente una correcta por pregunta
create unique index item_options_one_correct on public.item_options (item_id) where is_correct;

-- ---------------------------------------------------------------------
-- Personas, roles e invitaciones
-- ---------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text check (char_length(display_name) <= 80),
  region text check (char_length(region) <= 60),
  ugel text check (char_length(ugel) <= 120),
  terms_accepted_at timestamptz,
  terms_version text,
  marketing_consent boolean not null default false,
  access_granted_at timestamptz,   -- se llena al canjear una invitación válida
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.staff (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role public.staff_role not null,
  created_at timestamptz not null default now()
);

create table public.invitations (
  id uuid primary key default gen_random_uuid(),
  code_hash text not null unique,  -- sha256 del código; el código en claro no se guarda
  note text check (char_length(note) <= 200),
  max_uses int not null default 1 check (max_uses between 1 and 1000),
  uses int not null default 0,
  expires_at timestamptz not null default now() + interval '30 days',
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create table public.invitation_redemptions (
  invitation_id uuid not null references public.invitations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  redeemed_at timestamptz not null default now(),
  primary key (invitation_id, user_id)
);

-- ---------------------------------------------------------------------
-- Aprendizaje
-- ---------------------------------------------------------------------
create table public.enrollments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  program_id uuid not null references public.programs(id),
  specialty_id uuid not null references public.specialties(id),
  exam_date date,
  daily_minutes int not null default 45 check (daily_minutes between 10 and 240),
  created_at timestamptz not null default now(),
  unique (user_id, program_id)
);

create table public.study_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  enrollment_id uuid not null references public.enrollments(id) on delete cascade,
  kind public.session_kind not null,
  status public.session_status not null default 'active',
  item_ids uuid[] not null,
  time_limit_seconds int,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  report jsonb
);
create index on public.study_sessions (user_id, started_at desc);

create table public.attempts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  session_id uuid not null references public.study_sessions(id) on delete cascade,
  item_id uuid not null references public.items(id) on delete cascade,
  option_id uuid references public.item_options(id) on delete set null,
  is_correct boolean not null,
  time_ms int check (time_ms between 0 and 3600000),
  error_tag text check (error_tag in ('lectura','concepto','norma','distractor','tiempo','otro')),
  created_at timestamptz not null default now(),
  unique (session_id, item_id)
);
create index on public.attempts (user_id, created_at desc);
create index on public.attempts (user_id, item_id);

create table public.item_reviews (
  user_id uuid not null references auth.users(id) on delete cascade,
  item_id uuid not null references public.items(id) on delete cascade,
  due_at timestamptz not null,
  interval_days numeric(8,2) not null default 0,
  reps int not null default 0,
  lapses int not null default 0,
  last_correct boolean,
  updated_at timestamptz not null default now(),
  primary key (user_id, item_id)
);
create index on public.item_reviews (user_id, due_at);

-- ---------------------------------------------------------------------
-- Tutor IA y consumo
-- ---------------------------------------------------------------------
create table public.ai_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null default (now() at time zone 'America/Lima')::date,
  requests int not null default 0,
  input_tokens bigint not null default 0,
  output_tokens bigint not null default 0,
  cost_usd numeric(10,5) not null default 0,
  primary key (user_id, day)
);

create table public.tutor_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  item_id uuid references public.items(id) on delete set null,
  role text not null check (role in ('user','assistant')),
  content text not null check (char_length(content) <= 12000),
  created_at timestamptz not null default now()
);
create index on public.tutor_messages (user_id, created_at desc);

-- Ajustes globales (límites, tope de gasto). Solo staff/servidor.
create table public.app_settings (
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now()
);
insert into public.app_settings (key, value) values
  ('ai_daily_requests_per_user', '30'),
  ('ai_daily_budget_usd', '5'),
  ('terms_version', '"2026-12-beta"');

-- ---------------------------------------------------------------------
-- Auditoría de acciones del staff
-- ---------------------------------------------------------------------
create table public.audit_log (
  id bigint generated always as identity primary key,
  actor uuid,
  action text not null,
  entity text not null,
  entity_id uuid,
  data jsonb,
  at timestamptz not null default now()
);
