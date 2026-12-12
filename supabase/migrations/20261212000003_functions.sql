-- =====================================================================
-- Funciones (RPC) del MVP. Todas: security definer + search_path vacío,
-- validan auth.uid() y la pertenencia de cada recurso.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Utilidades privadas
-- ---------------------------------------------------------------------
create or replace function private.require_access()
returns uuid language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'No autenticado' using errcode = '28000';
  end if;
  if not private.has_access() then
    raise exception 'Tu cuenta aún no tiene acceso a la beta' using errcode = '42501';
  end if;
  return v_uid;
end $$;

create or replace function private.current_enrollment(p_uid uuid)
returns public.enrollments language sql stable security definer set search_path = ''
as $$
  select e.* from public.enrollments e where e.user_id = p_uid order by e.created_at desc limit 1;
$$;

create or replace function private.setting(p_key text)
returns jsonb language sql stable security definer set search_path = ''
as $$ select value from public.app_settings where key = p_key $$;

-- Pregunta para el docente, SIN la correcta ni explicaciones
create or replace function private.item_public(p_item_id uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'id', i.id,
    'context', i.context,
    'stem', i.stem,
    'section', jsonb_build_object('slug', s.slug, 'name', s.name),
    'topic', t.name,
    'options', (
      select jsonb_agg(jsonb_build_object('id', o.id, 'label', o.label, 'body', o.body) order by o.label)
      from public.item_options o where o.item_id = i.id
    )
  )
  from public.items i
  join public.program_sections s on s.id = i.section_id
  left join public.topics t on t.id = i.topic_id
  where i.id = p_item_id;
$$;

-- Retroalimentación completa (solo después de responder)
create or replace function private.item_feedback(p_item_id uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object(
    'correct_option_id', (select o.id from public.item_options o where o.item_id = i.id and o.is_correct),
    'options', (
      select jsonb_agg(jsonb_build_object(
        'id', o.id, 'label', o.label, 'is_correct', o.is_correct,
        'explanation', o.explanation, 'error_type', o.error_type) order by o.label)
      from public.item_options o where o.item_id = i.id
    ),
    'source', case when src.id is null then null else jsonb_build_object(
      'title', src.title, 'publisher', src.publisher, 'url', src.url, 'ref', i.source_ref) end
  )
  from public.items i
  left join public.sources src on src.id = i.source_id
  where i.id = p_item_id;
$$;

revoke all on all functions in schema private from public, anon;

-- ---------------------------------------------------------------------
-- Invitaciones
-- ---------------------------------------------------------------------
create or replace function public.redeem_invite(p_code text, p_terms_version text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_inv public.invitations;
  v_terms text := (select private.setting('terms_version')) #>> '{}';
begin
  if v_uid is null then raise exception 'No autenticado' using errcode = '28000'; end if;
  if p_code is null or char_length(p_code) not between 6 and 64 then
    raise exception 'Código inválido' using errcode = '22023';
  end if;
  if p_terms_version is distinct from v_terms then
    raise exception 'Debes aceptar los términos vigentes' using errcode = '22023';
  end if;

  select * into v_inv from public.invitations
   where code_hash = encode(extensions.digest(upper(trim(p_code)), 'sha256'), 'hex')
   for update;

  if v_inv.id is null or v_inv.expires_at < now() or v_inv.uses >= v_inv.max_uses then
    raise exception 'Código inválido o vencido' using errcode = '22023';
  end if;

  insert into public.invitation_redemptions (invitation_id, user_id) values (v_inv.id, v_uid)
  on conflict do nothing;
  if found then
    update public.invitations set uses = uses + 1 where id = v_inv.id;
  end if;

  update public.profiles
     set access_granted_at = coalesce(access_granted_at, now()),
         terms_accepted_at = now(), terms_version = v_terms, updated_at = now()
   where id = v_uid;
  return true;
end $$;

-- Acepta términos nuevos sin código (usuarios que ya tienen acceso)
create or replace function public.accept_terms(p_terms_version text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := (select auth.uid());
begin
  if v_uid is null then raise exception 'No autenticado' using errcode = '28000'; end if;
  if p_terms_version is distinct from ((select private.setting('terms_version')) #>> '{}') then
    raise exception 'Versión de términos inválida' using errcode = '22023';
  end if;
  update public.profiles set terms_accepted_at = now(), terms_version = p_terms_version, updated_at = now()
   where id = v_uid;
  return true;
end $$;

create or replace function public.create_invitation(p_note text, p_max_uses int default 1, p_days int default 30)
returns text language plpgsql security definer set search_path = ''
as $$
declare v_code text;
begin
  if not private.is_staff('admin') then raise exception 'Solo administradores' using errcode = '42501'; end if;
  if p_max_uses not between 1 and 1000 or p_days not between 1 and 365 then
    raise exception 'Parámetros fuera de rango' using errcode = '22023';
  end if;
  -- 10 caracteres sin ambigüedades (sin 0/O/1/I)
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + (get_byte(b, i) % 32), 1), '')
    into v_code
    from (select extensions.gen_random_bytes(10) as b) r, generate_series(0, 9) i;
  insert into public.invitations (code_hash, note, max_uses, expires_at, created_by)
  values (encode(extensions.digest(v_code, 'sha256'), 'hex'), left(p_note, 200), p_max_uses,
          now() + make_interval(days => p_days), (select auth.uid()));
  return v_code;  -- se muestra una sola vez
end $$;

-- ---------------------------------------------------------------------
-- Inscripción
-- ---------------------------------------------------------------------
create or replace function public.enroll(p_program_slug text, p_specialty_id uuid, p_exam_date date, p_daily_minutes int)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_program public.programs;
  v_id uuid;
begin
  select * into v_program from public.programs where slug = p_program_slug and is_active;
  if v_program.id is null then raise exception 'Programa no disponible' using errcode = '22023'; end if;
  if not exists (select 1 from public.specialties where id = p_specialty_id and program_id = v_program.id and is_active) then
    raise exception 'Especialidad inválida' using errcode = '22023';
  end if;
  if p_exam_date is not null and (p_exam_date < current_date or p_exam_date > current_date + 730) then
    raise exception 'Fecha de examen fuera de rango' using errcode = '22023';
  end if;
  if p_daily_minutes not between 10 and 240 then
    raise exception 'Minutos diarios fuera de rango' using errcode = '22023';
  end if;

  insert into public.enrollments (user_id, program_id, specialty_id, exam_date, daily_minutes)
  values (v_uid, v_program.id, p_specialty_id, coalesce(p_exam_date, v_program.default_exam_date), p_daily_minutes)
  on conflict (user_id, program_id) do update
    set specialty_id = excluded.specialty_id, exam_date = excluded.exam_date, daily_minutes = excluded.daily_minutes
  returning id into v_id;
  return v_id;
end $$;

-- ---------------------------------------------------------------------
-- Sesiones de estudio
-- ---------------------------------------------------------------------
create or replace function public.start_session(p_kind public.session_kind)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_e public.enrollments := private.current_enrollment(v_uid);
  v_items uuid[];
  v_limit int;
  v_total_q int;
  v_id uuid;
  v_recent int;
begin
  if v_e.id is null then raise exception 'Primero elige tu especialidad' using errcode = '22023'; end if;

  -- Freno anti-extracción del banco: máx. 40 sesiones por día
  select count(*) into v_recent from public.study_sessions
   where user_id = v_uid and started_at > now() - interval '1 day';
  if v_recent >= 40 then raise exception 'Límite diario de sesiones alcanzado' using errcode = '54000'; end if;

  -- Cierra sesiones activas anteriores del mismo tipo
  update public.study_sessions set status = 'abandoned', finished_at = now()
   where user_id = v_uid and kind = p_kind and status = 'active';

  create temp table if not exists _eligible (item_id uuid, section_id uuid, scope public.section_scope,
    due boolean, seen boolean, wrong boolean, rnd double precision) on commit drop;
  truncate _eligible;
  insert into _eligible
  select i.id, i.section_id, s.scope,
         coalesce(r.due_at <= now(), false),
         r.item_id is not null,
         coalesce(r.last_correct = false, false),
         random()
    from public.items i
    join public.program_sections s on s.id = i.section_id
    left join public.item_reviews r on r.item_id = i.id and r.user_id = v_uid
   where i.program_id = v_e.program_id
     and i.status = 'published'
     and (i.specialty_id is null or i.specialty_id = v_e.specialty_id);

  if p_kind = 'practice' then
    select array_agg(item_id) into v_items from (
      select item_id from _eligible
       order by due desc, (not seen) desc, wrong desc, rnd limit 10) x;
  elsif p_kind = 'review' then
    select array_agg(item_id) into v_items from (
      select item_id from _eligible where due order by rnd limit 15) x;
  elsif p_kind = 'diagnostic' then
    select array_agg(item_id) into v_items from (
      (select item_id from _eligible where scope = 'common' order by seen, rnd limit 5)
      union all
      (select item_id from _eligible where scope = 'specialty' order by seen, rnd limit 15)) x;
    v_limit := 40 * 60;
  elsif p_kind = 'mock' then
    select sum(question_count) into v_total_q from public.program_sections where program_id = v_e.program_id;
    select array_agg(item_id) into v_items from (
      select e.item_id from (
        select el.item_id, row_number() over (partition by el.section_id order by el.seen, el.rnd) rn, el.section_id
          from _eligible el) e
      join public.program_sections s on s.id = e.section_id
      where e.rn <= greatest(1, round(25.0 * s.question_count / v_total_q))) x;
    v_limit := 75 * 60;
  end if;

  if v_items is null or cardinality(v_items) = 0 then
    if p_kind = 'review' then
      raise exception 'No tienes repasos pendientes por hoy' using errcode = 'P0002';
    end if;
    raise exception 'Aún no hay preguntas publicadas para tu especialidad' using errcode = 'P0002';
  end if;

  insert into public.study_sessions (user_id, enrollment_id, kind, item_ids, time_limit_seconds)
  values (v_uid, v_e.id, p_kind, v_items, v_limit)
  returning id into v_id;
  return v_id;
end $$;

-- Datos para pintar una sesión. En diagnóstico/simulacro en curso NO se
-- revela si la respuesta fue correcta.
create or replace function public.get_session(p_session_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_s public.study_sessions;
  v_reveal boolean;
begin
  select * into v_s from public.study_sessions where id = p_session_id and user_id = v_uid;
  if v_s.id is null then raise exception 'Sesión no encontrada' using errcode = 'P0002'; end if;
  v_reveal := v_s.kind in ('practice','review') or v_s.status <> 'active';

  return jsonb_build_object(
    'id', v_s.id, 'kind', v_s.kind, 'status', v_s.status,
    'started_at', v_s.started_at, 'time_limit_seconds', v_s.time_limit_seconds,
    'server_now', now(), 'report', v_s.report,
    'items', (
      select jsonb_agg(
        private.item_public(x.item_id)
        || jsonb_build_object('answer',
             case when a.id is null then null
                  else jsonb_build_object('option_id', a.option_id, 'attempt_id', a.id, 'error_tag', a.error_tag)
                       || case when v_reveal then jsonb_build_object('is_correct', a.is_correct, 'feedback', private.item_feedback(x.item_id))
                               else '{}'::jsonb end
             end)
        order by x.ord)
      from unnest(v_s.item_ids) with ordinality as x(item_id, ord)
      left join public.attempts a on a.session_id = v_s.id and a.item_id = x.item_id
    )
  );
end $$;

create or replace function public.submit_answer(p_session_id uuid, p_item_id uuid, p_option_id uuid, p_time_ms int)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_s public.study_sessions;
  v_correct boolean;
  v_r public.item_reviews;
  v_interval numeric;
begin
  select * into v_s from public.study_sessions where id = p_session_id and user_id = v_uid for update;
  if v_s.id is null then raise exception 'Sesión no encontrada' using errcode = 'P0002'; end if;
  if v_s.status <> 'active' then raise exception 'La sesión ya terminó' using errcode = '22023'; end if;
  if v_s.time_limit_seconds is not null
     and now() > v_s.started_at + make_interval(secs => v_s.time_limit_seconds + 30) then
    return jsonb_build_object('saved', false, 'expired', true, 'report', public.finish_session(p_session_id));
  end if;
  if not (p_item_id = any (v_s.item_ids)) then
    raise exception 'La pregunta no pertenece a esta sesión' using errcode = '22023';
  end if;
  select o.is_correct into v_correct from public.item_options o where o.id = p_option_id and o.item_id = p_item_id;
  if v_correct is null then raise exception 'Alternativa inválida' using errcode = '22023'; end if;

  insert into public.attempts (user_id, session_id, item_id, option_id, is_correct, time_ms)
  values (v_uid, p_session_id, p_item_id, p_option_id, v_correct, least(greatest(coalesce(p_time_ms, 0), 0), 3600000))
  on conflict (session_id, item_id) do nothing;
  if not found then raise exception 'Ya respondiste esta pregunta' using errcode = '23505'; end if;

  -- Repaso espaciado (versión simple; FSRS completo en fase 2)
  select * into v_r from public.item_reviews where user_id = v_uid and item_id = p_item_id;
  if v_correct then
    v_interval := case when v_r.reps is null or v_r.reps = 0 then 2 else greatest(v_r.interval_days * 2.5, 2) end;
  else
    v_interval := 1;
  end if;
  insert into public.item_reviews (user_id, item_id, due_at, interval_days, reps, lapses, last_correct, updated_at)
  values (v_uid, p_item_id, now() + make_interval(secs => (v_interval * 86400)::int), v_interval,
          case when v_correct then 1 else 0 end, case when v_correct then 0 else 1 end, v_correct, now())
  on conflict (user_id, item_id) do update set
    due_at = excluded.due_at, interval_days = excluded.interval_days,
    reps = case when v_correct then public.item_reviews.reps + 1 else 0 end,
    lapses = public.item_reviews.lapses + case when v_correct then 0 else 1 end,
    last_correct = v_correct, updated_at = now();

  if v_s.kind in ('practice','review') then
    return jsonb_build_object('saved', true, 'is_correct', v_correct, 'feedback', private.item_feedback(p_item_id));
  end if;
  return jsonb_build_object('saved', true);
end $$;

create or replace function public.finish_session(p_session_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_s public.study_sessions;
  v_report jsonb;
begin
  select * into v_s from public.study_sessions where id = p_session_id and user_id = v_uid for update;
  if v_s.id is null then raise exception 'Sesión no encontrada' using errcode = 'P0002'; end if;
  if v_s.status = 'finished' then return v_s.report; end if;

  select jsonb_build_object(
    'total', cardinality(v_s.item_ids),
    'answered', (select count(*) from public.attempts a where a.session_id = v_s.id),
    'correct', (select count(*) from public.attempts a where a.session_id = v_s.id and a.is_correct),
    'avg_seconds', (select round(avg(a.time_ms) / 1000.0) from public.attempts a where a.session_id = v_s.id),
    'by_section', coalesce((
      select jsonb_agg(jsonb_build_object(
        'section', s.name, 'slug', s.slug, 'total', x.total, 'correct', x.correct,
        'points', x.correct * s.points_per_question, 'max_points', x.total * s.points_per_question) order by s.ord)
      from (
        select i.section_id, count(*) total, count(*) filter (where a.is_correct) correct
          from unnest(v_s.item_ids) u(item_id)
          join public.items i on i.id = u.item_id
          left join public.attempts a on a.session_id = v_s.id and a.item_id = u.item_id
         group by i.section_id) x
      join public.program_sections s on s.id = x.section_id), '[]'::jsonb)
  ) into v_report;

  update public.study_sessions set status = 'finished', finished_at = now(), report = v_report where id = v_s.id;
  return v_report;
end $$;

create or replace function public.tag_error(p_attempt_id uuid, p_tag text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := private.require_access();
begin
  if p_tag is not null and p_tag not in ('lectura','concepto','norma','distractor','tiempo','otro') then
    raise exception 'Etiqueta inválida' using errcode = '22023';
  end if;
  update public.attempts set error_tag = p_tag
   where id = p_attempt_id and user_id = v_uid and not is_correct;
  return found;
end $$;

-- ---------------------------------------------------------------------
-- Puntaje proyectado sobre el máximo del programa
-- ---------------------------------------------------------------------
create or replace function public.projected_score()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_e public.enrollments := private.current_enrollment(v_uid);
  v_p public.programs;
  v_sections jsonb;
  v_total numeric := 0; v_var numeric := 0; v_n int := 0;
begin
  if v_e.id is null then return null; end if;
  select * into v_p from public.programs where id = v_e.program_id;

  with w as (
    select i.section_id, a.is_correct,
           exp(-extract(epoch from now() - a.created_at) / 86400.0 / 30.0)
             * case when ss.kind in ('mock','diagnostic') then 1.5 else 1 end as wt
      from public.attempts a
      join public.items i on i.id = a.item_id
      join public.study_sessions ss on ss.id = a.session_id
     where a.user_id = v_uid and i.program_id = v_e.program_id
  ), per as (
    select s.id, s.name, s.slug, s.ord, s.question_count, s.points_per_question,
           count(w.*)::int as n,
           -- prior suave: media 0,4 con fuerza 2
           (coalesce(sum(w.wt) filter (where w.is_correct), 0) + 0.8) / (coalesce(sum(w.wt), 0) + 2) as p
      from public.program_sections s
      left join w on w.section_id = s.id
     where s.program_id = v_e.program_id
     group by s.id
  )
  select jsonb_agg(jsonb_build_object(
           'slug', slug, 'name', name, 'attempts', n, 'p_correct', round(p, 3),
           'points', round(question_count * points_per_question * p, 1),
           'max_points', question_count * points_per_question) order by ord),
         sum(question_count * points_per_question * p),
         sum(question_count * p * (1 - p) * points_per_question ^ 2),
         sum(n)
    into v_sections, v_total, v_var, v_n
    from per;

  return jsonb_build_object(
    'program', v_p.name, 'max_score', v_p.max_score, 'pass_score', v_p.pass_score,
    'score', round(v_total, 0),
    'low', greatest(0, round(v_total - 1.64 * sqrt(v_var), 0)),
    'high', least(v_p.max_score, round(v_total + 1.64 * sqrt(v_var), 0)),
    'attempts', v_n,
    'evidence', case when v_n < 20 then 'limitada' when v_n < 60 then 'media' else 'buena' end,
    'sections', v_sections
  );
end $$;

create or replace function public.dashboard()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_e public.enrollments := private.current_enrollment(v_uid);
begin
  return jsonb_build_object(
    'enrollment', case when v_e.id is null then null else jsonb_build_object(
       'id', v_e.id, 'exam_date', v_e.exam_date, 'daily_minutes', v_e.daily_minutes,
       'days_left', v_e.exam_date - (now() at time zone 'America/Lima')::date,
       'specialty', (select name from public.specialties where id = v_e.specialty_id),
       'program', (select name from public.programs where id = v_e.program_id)) end,
    'due_reviews', (select count(*) from public.item_reviews r
                     join public.items i on i.id = r.item_id and i.status = 'published'
                    where r.user_id = v_uid and r.due_at <= now()),
    'answered_today', (select count(*) from public.attempts
                        where user_id = v_uid and created_at >= date_trunc('day', now() at time zone 'America/Lima') at time zone 'America/Lima'),
    'has_diagnostic', exists (select 1 from public.study_sessions where user_id = v_uid and kind = 'diagnostic' and status = 'finished'),
    'score', case when v_e.id is null then null else public.projected_score() end,
    'recent', coalesce((select jsonb_agg(x) from (
       select id, kind, status, started_at, report from public.study_sessions
        where user_id = v_uid order by started_at desc limit 5) x), '[]'::jsonb)
  );
end $$;

-- ---------------------------------------------------------------------
-- Derechos ARCO: exportar mis datos
-- ---------------------------------------------------------------------
create or replace function public.export_my_data()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := (select auth.uid());
begin
  if v_uid is null then raise exception 'No autenticado' using errcode = '28000'; end if;
  return jsonb_build_object(
    'generated_at', now(),
    'profile', (select to_jsonb(p) from public.profiles p where p.id = v_uid),
    'enrollments', (select coalesce(jsonb_agg(to_jsonb(e)), '[]') from public.enrollments e where e.user_id = v_uid),
    'sessions', (select coalesce(jsonb_agg(to_jsonb(s) - 'item_ids'), '[]') from public.study_sessions s where s.user_id = v_uid),
    'attempts', (select coalesce(jsonb_agg(jsonb_build_object('item_id', a.item_id, 'is_correct', a.is_correct,
                   'time_ms', a.time_ms, 'error_tag', a.error_tag, 'created_at', a.created_at)), '[]')
                 from public.attempts a where a.user_id = v_uid),
    'tutor_messages', (select coalesce(jsonb_agg(jsonb_build_object('role', m.role, 'content', m.content,
                   'created_at', m.created_at)), '[]') from public.tutor_messages m where m.user_id = v_uid),
    'ai_usage', (select coalesce(jsonb_agg(to_jsonb(u)), '[]') from public.ai_usage u where u.user_id = v_uid)
  );
end $$;

-- ---------------------------------------------------------------------
-- Tutor IA: cuota atómica por usuario + tope global de gasto diario
-- ---------------------------------------------------------------------
create or replace function public.ai_try_consume()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_day date := (now() at time zone 'America/Lima')::date;
  v_limit int := coalesce((private.setting('ai_daily_requests_per_user'))::int, 30);
  v_budget numeric := coalesce((private.setting('ai_daily_budget_usd'))::numeric, 5);
  v_spent numeric;
  v_used int;
begin
  -- Serializa por usuario y día para evitar carreras
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || v_day::text, 0));

  select coalesce(sum(cost_usd), 0) into v_spent from public.ai_usage where day = v_day;
  if v_spent >= v_budget then
    return jsonb_build_object('allowed', false, 'reason', 'global_budget', 'remaining', 0);
  end if;

  insert into public.ai_usage (user_id, day, requests) values (v_uid, v_day, 0)
  on conflict (user_id, day) do nothing;
  select requests into v_used from public.ai_usage where user_id = v_uid and day = v_day for update;
  if v_used >= v_limit then
    return jsonb_build_object('allowed', false, 'reason', 'user_limit', 'remaining', 0);
  end if;
  update public.ai_usage set requests = requests + 1 where user_id = v_uid and day = v_day;
  return jsonb_build_object('allowed', true, 'remaining', v_limit - v_used - 1);
end $$;

-- Solo el servidor (service_role) registra tokens y costo
create or replace function public.ai_record_usage(p_user_id uuid, p_input bigint, p_output bigint, p_cost numeric)
returns void language sql security definer set search_path = ''
as $$
  update public.ai_usage
     set input_tokens = input_tokens + greatest(p_input, 0),
         output_tokens = output_tokens + greatest(p_output, 0),
         cost_usd = cost_usd + greatest(p_cost, 0)
   where user_id = p_user_id and day = (now() at time zone 'America/Lima')::date;
$$;

-- Contexto de una pregunta para el tutor: solo si el docente ya la respondió
-- y la sesión permite ver la respuesta (no filtra respuestas de simulacros en curso).
create or replace function public.tutor_item_context(p_item_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_uid uuid := private.require_access();
begin
  if not exists (
    select 1 from public.attempts a
      join public.study_sessions s on s.id = a.session_id
     where a.user_id = v_uid and a.item_id = p_item_id
       and (s.kind in ('practice','review') or s.status <> 'active')
  ) then
    raise exception 'Responde la pregunta antes de consultar al tutor' using errcode = '42501';
  end if;
  return private.item_public(p_item_id) || private.item_feedback(p_item_id);
end $$;

-- ---------------------------------------------------------------------
-- Permisos de ejecución
-- ---------------------------------------------------------------------
revoke all on all functions in schema public from public, anon;
grant execute on function
  public.redeem_invite(text, text), public.accept_terms(text), public.create_invitation(text, int, int),
  public.enroll(text, uuid, date, int), public.start_session(public.session_kind),
  public.get_session(uuid), public.submit_answer(uuid, uuid, uuid, int), public.finish_session(uuid),
  public.tag_error(uuid, text), public.projected_score(), public.dashboard(), public.export_my_data(),
  public.ai_try_consume(), public.tutor_item_context(uuid)
to authenticated;
revoke execute on function public.ai_record_usage(uuid, bigint, bigint, numeric) from authenticated;
grant execute on function public.ai_record_usage(uuid, bigint, bigint, numeric) to service_role;
