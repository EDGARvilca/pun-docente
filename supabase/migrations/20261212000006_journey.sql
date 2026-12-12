-- Estructura v2: práctica por tema, camino de estudio, racha y minutos.

-- Temas de Ciencia y Tecnología (competencias del CNEB)
do $mig$ begin
if exists (select 1 from public.programs where id = '00000000-0000-4000-8000-000000000001') then
update public.topics set name = 'Ecosistemas, ambiente y sostenibilidad', weight = 2, ord = 9
 where id = '00000000-0000-4000-8000-000000000308';
insert into public.topics (id, program_id, section_id, specialty_id, name, weight, ord) values
  ('00000000-0000-4000-8000-000000000309', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000205', 'Indagación científica', 3, 6),
  ('00000000-0000-4000-8000-000000000310', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000205', 'Seres vivos, cuerpo humano y salud', 3, 7),
  ('00000000-0000-4000-8000-000000000311', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000102', '00000000-0000-4000-8000-000000000205', 'Materia, energía y fuerzas', 3, 8)
on conflict (id) do nothing;
end if;
end $mig$;

-- Práctica por tema: 10 casos del tema, priorizando pendientes, nuevos y fallados
create or replace function public.start_topic_practice(p_topic_id uuid)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_e public.enrollments := private.current_enrollment(v_uid);
  v_items uuid[];
  v_id uuid;
  v_recent int;
begin
  if v_e.id is null then raise exception 'Primero elige tu especialidad' using errcode = '22023'; end if;

  -- Mismo freno anti-extracción que start_session
  select count(*) into v_recent from public.study_sessions
   where user_id = v_uid and started_at > now() - interval '1 day';
  if v_recent >= 40 then raise exception 'Límite diario de sesiones alcanzado' using errcode = '54000'; end if;

  update public.study_sessions set status = 'abandoned', finished_at = now()
   where user_id = v_uid and kind = 'practice' and status = 'active';

  select array_agg(item_id) into v_items from (
    select i.id as item_id
      from public.items i
      left join public.item_reviews r on r.item_id = i.id and r.user_id = v_uid
     where i.program_id = v_e.program_id
       and i.status = 'published'
       and i.topic_id = p_topic_id
       and (i.specialty_id is null or i.specialty_id = v_e.specialty_id)
     order by coalesce(r.due_at <= now(), false) desc, (r.item_id is null) desc,
              coalesce(r.last_correct = false, false) desc, random()
     limit 10) x;

  if v_items is null or cardinality(v_items) = 0 then
    raise exception 'Este tema aún no tiene preguntas publicadas' using errcode = 'P0002';
  end if;

  insert into public.study_sessions (user_id, enrollment_id, kind, item_ids, time_limit_seconds)
  values (v_uid, v_e.id, 'practice', v_items, null)
  returning id into v_id;
  return v_id;
end $$;

-- Camino de estudio: temas con peso, dominio y evidencia + racha y minutos
create or replace function public.my_journey()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := private.require_access();
  v_e public.enrollments := private.current_enrollment(v_uid);
  v_today date := (now() at time zone 'America/Lima')::date;
  v_streak int := 0;
  v_day date;
begin
  if v_e.id is null then raise exception 'Primero elige tu especialidad' using errcode = '22023'; end if;

  -- Racha: días seguidos con al menos una respuesta (hoy o ayer como último día)
  v_day := v_today;
  if not exists (select 1 from public.attempts where user_id = v_uid
                  and (created_at at time zone 'America/Lima')::date = v_today) then
    v_day := v_today - 1;
  end if;
  while exists (select 1 from public.attempts where user_id = v_uid
                 and (created_at at time zone 'America/Lima')::date = v_day) loop
    v_streak := v_streak + 1;
    v_day := v_day - 1;
    exit when v_streak > 1000;
  end loop;

  return jsonb_build_object(
    'streak', v_streak,
    'daily_minutes', v_e.daily_minutes,
    'minutes_today', (select coalesce(round(sum(least(time_ms, 600000)) / 60000.0), 0) from public.attempts
                       where user_id = v_uid and (created_at at time zone 'America/Lima')::date = v_today),
    'week', (select jsonb_agg(jsonb_build_object('day', d::date, 'minutes',
               (select coalesce(round(sum(least(time_ms, 600000)) / 60000.0), 0) from public.attempts
                 where user_id = v_uid and (created_at at time zone 'America/Lima')::date = d::date)) order by d)
             from generate_series(v_today - 6, v_today, interval '1 day') d),
    'active_session', (select jsonb_build_object('id', s.id, 'kind', s.kind,
                         'answered', (select count(*) from public.attempts a where a.session_id = s.id),
                         'total', cardinality(s.item_ids))
                         from public.study_sessions s
                        where s.user_id = v_uid and s.status = 'active'
                          and (s.time_limit_seconds is null or s.started_at + make_interval(secs => s.time_limit_seconds) > now())
                        order by s.started_at desc limit 1),
    'topics', coalesce((
      with t as (
        select tp.id, tp.name, tp.weight, tp.ord, ps.name as section, ps.ord as section_ord, ps.slug as section_slug,
               ps.question_count * ps.points_per_question as section_points,
               sum(tp.weight) over (partition by tp.section_id) as section_weight
          from public.topics tp
          join public.program_sections ps on ps.id = tp.section_id
         where tp.program_id = v_e.program_id
           and (tp.specialty_id is null or tp.specialty_id = v_e.specialty_id)
      ), stats as (
        select i.topic_id,
               count(distinct i.id) filter (where i.status = 'published') as items,
               count(a.id) as attempts,
               sum(case when a.is_correct then exp(-extract(epoch from now() - a.created_at) / 2592000.0) else 0 end) as cw,
               sum(exp(-extract(epoch from now() - a.created_at) / 2592000.0)) filter (where a.id is not null) as nw,
               max(a.created_at) as last_at
          from public.items i
          left join public.attempts a on a.item_id = i.id and a.user_id = v_uid
         where i.program_id = v_e.program_id and i.status = 'published'
         group by i.topic_id
      )
      select jsonb_agg(jsonb_build_object(
               'id', t.id, 'name', t.name, 'section', t.section, 'section_slug', t.section_slug,
               'exam_pct', round(100.0 * t.section_points * t.weight / t.section_weight
                                 / (select sum(question_count * points_per_question) from public.program_sections
                                     where program_id = v_e.program_id), 1),
               'items', coalesce(s.items, 0),
               'attempts', coalesce(s.attempts, 0),
               'mastery', round(((coalesce(s.cw, 0) + 0.8) / (coalesce(s.nw, 0) + 2))::numeric, 3),
               'evidence', case when coalesce(s.attempts, 0) = 0 then 'sin datos'
                                when s.attempts < 5 then 'limitada'
                                when s.attempts < 15 then 'media' else 'buena' end,
               'last_at', s.last_at)
             order by t.section_ord, t.ord)
        from t left join stats s on s.topic_id = t.id), '[]'::jsonb)
  );
end $$;

revoke all on function public.start_topic_practice(uuid) from public, anon;
revoke all on function public.my_journey() from public, anon;
grant execute on function public.start_topic_practice(uuid) to authenticated;
grant execute on function public.my_journey() to authenticated;
