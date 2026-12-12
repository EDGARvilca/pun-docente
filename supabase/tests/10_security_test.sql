-- Pruebas de seguridad y flujo. Ejecutar sobre una BD con migraciones + seed.
-- Cada bloque falla con exception si algo no cumple.
\set ON_ERROR_STOP 1
grant all on all tables in schema public to service_role;

insert into auth.users (id, email) values
  ('11111111-1111-4111-8111-111111111111', 'docente@example.com'),
  ('22222222-2222-4222-8222-222222222222', 'otro@example.com'),
  ('33333333-3333-4333-8333-333333333333', 'admin@example.com'),
  ('44444444-4444-4444-8444-444444444444', 'sininvitacion@example.com');
insert into public.staff (user_id, role) values ('33333333-3333-4333-8333-333333333333', 'admin');

create or replace function pg_temp.as_user(p uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', coalesce(p::text, ''), false);
  if p is null then execute 'set role anon'; else execute 'set role authenticated'; end if;
end $$;

-- 1) Anónimo no ve nada
select pg_temp.as_user(null);
do $$ begin
  begin perform 1 from public.programs; raise exception 'FALLO: anon lee programs';
  exception when insufficient_privilege then null; end;
  begin perform public.dashboard(); raise exception 'FALLO: anon ejecuta dashboard';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 2) Admin crea invitación; el código no se guarda en claro
select pg_temp.as_user('33333333-3333-4333-8333-333333333333');
create temp table codes as select public.create_invitation('piloto', 2, 30) as code;
reset role;
do $$ begin
  if exists (select 1 from public.invitations i, codes c where i.code_hash = c.code) then
    raise exception 'FALLO: código guardado en claro'; end if;
end $$;
grant select on codes to authenticated;

-- 3) Docente sin canjear no puede estudiar
select pg_temp.as_user('44444444-4444-4444-8444-444444444444');
do $$ begin
  begin perform public.start_session('practice'); raise exception 'FALLO: sin acceso inicia sesión';
  exception when insufficient_privilege then null; end;
  begin perform public.redeem_invite('ZZZZZZZZZZ', '2026-12-beta'); raise exception 'FALLO: código falso aceptado';
  exception when invalid_parameter_value then null; end;
  begin perform public.create_invitation('x', 1, 1); raise exception 'FALLO: docente crea invitaciones';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 4) Canje válido y matrícula
select pg_temp.as_user('11111111-1111-4111-8111-111111111111');
select public.redeem_invite((select code from codes), '2026-12-beta');
select public.enroll('pun-2026-2027', '00000000-0000-4000-8000-000000000205', '2027-08-01', 45);
reset role;
select pg_temp.as_user('22222222-2222-4222-8222-222222222222');
select public.redeem_invite(lower((select code from codes)), '2026-12-beta');  -- insensible a mayúsculas
select public.enroll('pun-2026-2027', '00000000-0000-4000-8000-000000000205', null, 30);
reset role;
-- tercer canje del mismo código (max 2) debe fallar
select pg_temp.as_user('44444444-4444-4444-8444-444444444444');
do $$ begin
  begin perform public.redeem_invite((select code from codes), '2026-12-beta'); raise exception 'FALLO: código usado más veces de lo permitido';
  exception when invalid_parameter_value then null; end;
end $$;
reset role;

-- 5) El docente no puede leer el banco ni la alternativa correcta
select pg_temp.as_user('11111111-1111-4111-8111-111111111111');
do $$
declare n int; v_sess uuid; v_s jsonb; v_item uuid; v_opt uuid; v_res jsonb;
begin
  select count(*) into n from public.items; if n <> 0 then raise exception 'FALLO: docente ve items (%)', n; end if;
  select count(*) into n from public.item_options; if n <> 0 then raise exception 'FALLO: docente ve opciones'; end if;
  begin update public.profiles set access_granted_at = now(); raise exception 'FALLO: puede tocar access_granted_at';
  exception when insufficient_privilege then null; end;
  begin insert into public.attempts (user_id, session_id, item_id, is_correct) values (auth.uid(), gen_random_uuid(), gen_random_uuid(), true);
    raise exception 'FALLO: inserta intentos directo';
  exception when insufficient_privilege then null; end;

  -- Simulacro: no revela correctas mientras está activo
  v_sess := public.start_session('mock');
  v_s := public.get_session(v_sess);
  if v_s::text like '%is_correct%' or v_s::text like '%explanation%' then raise exception 'FALLO: simulacro revela respuestas'; end if;
  v_item := (v_s->'items'->0->>'id')::uuid;
  v_opt := (v_s->'items'->0->'options'->0->>'id')::uuid;
  v_res := public.submit_answer(v_sess, v_item, v_opt, 30000);
  if v_res ? 'is_correct' then raise exception 'FALLO: submit en simulacro revela respuesta'; end if;
  begin perform public.tutor_item_context(v_item); raise exception 'FALLO: tutor revela pregunta de simulacro activo';
  exception when insufficient_privilege then null; end;
  begin perform public.submit_answer(v_sess, v_item, v_opt, 1); raise exception 'FALLO: responde dos veces';
  exception when unique_violation then null; end;
  perform public.finish_session(v_sess);
  v_s := public.get_session(v_sess);
  if v_s->'items'->0->'answer'->'feedback' is null then raise exception 'FALLO: no muestra revisión al terminar'; end if;
  perform public.tutor_item_context(v_item);  -- ahora sí

  -- Práctica: feedback inmediato
  v_sess := public.start_session('practice');
  v_s := public.get_session(v_sess);
  v_item := (v_s->'items'->0->>'id')::uuid;
  v_opt := (v_s->'items'->0->'options'->1->>'id')::uuid;
  v_res := public.submit_answer(v_sess, v_item, v_opt, 20000);
  if not (v_res ? 'is_correct') or v_res->'feedback'->'correct_option_id' is null then raise exception 'FALLO: práctica sin feedback'; end if;
  -- Opción de otra pregunta: rechazada
  begin perform public.submit_answer(v_sess, (v_s->'items'->1->>'id')::uuid, v_opt, 1); raise exception 'FALLO: acepta opción ajena';
  exception when invalid_parameter_value then null; end;

  if (public.projected_score()->>'score') is null then raise exception 'FALLO: sin puntaje'; end if;
  if (public.dashboard()->'enrollment') is null then raise exception 'FALLO: dashboard sin matrícula'; end if;
  if (public.export_my_data()->'attempts') = '[]'::jsonb then raise exception 'FALLO: exportación vacía'; end if;
  -- Camino de estudio: racha >= 1 hoy y temas de la especialidad (CyT) presentes
  if (public.my_journey()->>'streak')::int < 1 then raise exception 'FALLO: racha no cuenta hoy'; end if;
  if jsonb_array_length(public.my_journey()->'topics') < 4 then raise exception 'FALLO: faltan temas en el camino'; end if;
  if exists (select 1 from jsonb_array_elements(public.my_journey()->'topics') t where t->>'name' = 'Didáctica de la Matemática') then
    raise exception 'FALLO: muestra temas de otra especialidad'; end if;
end $$;
-- Práctica por tema: solo preguntas de ese tema
do $$
declare v_s uuid; n int;
begin
  v_s := public.start_topic_practice('00000000-0000-4000-8000-000000000301');
  select count(*) into n from public.study_sessions s, unnest(s.item_ids) x(i)
    join public.items it on it.id = x.i
   where s.id = v_s and it.topic_id <> '00000000-0000-4000-8000-000000000301';
  if n > 0 then raise exception 'FALLO: práctica por tema mezcla otros temas'; end if;
end $$;
reset role;

-- 6) Aislamiento entre usuarios
select pg_temp.as_user('22222222-2222-4222-8222-222222222222');
do $$
declare n int; v_other uuid;
begin
  select count(*) into n from public.attempts where user_id <> auth.uid(); if n <> 0 then raise exception 'FALLO: ve intentos ajenos'; end if;
  select count(*) into n from public.study_sessions; if n <> 0 then raise exception 'FALLO: ve sesiones ajenas'; end if;
  select count(*) into n from public.profiles; if n <> 1 then raise exception 'FALLO: ve perfiles ajenos (%)', n; end if;
  select count(*) into n from public.invitations; if n <> 0 then raise exception 'FALLO: ve invitaciones'; end if;
  select count(*) into n from public.audit_log; if n <> 0 then raise exception 'FALLO: ve auditoría'; end if;
  reset role;
  select id into v_other from public.study_sessions where user_id = '11111111-1111-4111-8111-111111111111' limit 1;
  perform pg_temp.as_user('22222222-2222-4222-8222-222222222222');
  begin perform public.get_session(v_other); raise exception 'FALLO: lee sesión ajena';
  exception when no_data_found then null; end;
  begin perform public.ai_record_usage(auth.uid(), 1, 1, -100); raise exception 'FALLO: docente registra costo IA';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 7) Cuota del tutor
update public.app_settings set value = '3' where key = 'ai_daily_requests_per_user';
select pg_temp.as_user('22222222-2222-4222-8222-222222222222');
do $$
declare i int; r jsonb;
begin
  for i in 1..3 loop r := public.ai_try_consume(); if not (r->>'allowed')::boolean then raise exception 'FALLO: cuota antes de tiempo'; end if; end loop;
  r := public.ai_try_consume(); if (r->>'allowed')::boolean then raise exception 'FALLO: supera la cuota'; end if;
end $$;
reset role;

-- 8) Doble control: un revisor no publica su propia pregunta
insert into public.staff (user_id, role) values ('44444444-4444-4444-8444-444444444444', 'reviewer');
select pg_temp.as_user('44444444-4444-4444-8444-444444444444');
do $$
declare v uuid;
begin
  insert into public.items (program_id, section_id, stem, created_by, status)
  values ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', '¿Pregunta de prueba?', auth.uid(), 'draft')
  returning id into v;
  insert into public.item_options (item_id, label, body, is_correct) values (v,'A','a',true),(v,'B','b',false),(v,'C','c',false);
  begin update public.items set status = 'published' where id = v; raise exception 'FALLO: revisor publica lo suyo';
  exception when insufficient_privilege then null; end;
  begin insert into public.items (program_id, section_id, stem, created_by, status)
    values ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', '¿Directo publicada?', auth.uid(), 'published');
    raise exception 'FALLO: inserta publicada';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.as_user('33333333-3333-4333-8333-333333333333');
update public.items set status = 'published' where stem = '¿Pregunta de prueba?';
reset role;
do $$ begin
  if not exists (select 1 from public.audit_log where entity = 'items' and data->>'status_to' = 'published') then
    raise exception 'FALLO: no audita publicación'; end if;
end $$;


-- 10) save_item: docente no puede; staff guarda y cambia la correcta sin chocar
select pg_temp.as_user('11111111-1111-4111-8111-111111111111');
do $$ begin
  begin perform public.save_item('{"options":[]}'); raise exception 'FALLO: docente guarda preguntas';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.as_user('44444444-4444-4444-8444-444444444444');
do $$
declare v uuid; n int;
begin
  v := public.save_item(jsonb_build_object('program_id','00000000-0000-4000-8000-000000000001',
    'section_id','00000000-0000-4000-8000-000000000101','stem','¿Nueva pregunta?',
    'options', jsonb_build_array(
      jsonb_build_object('label','A','body','uno','is_correct',true),
      jsonb_build_object('label','B','body','dos','is_correct',false),
      jsonb_build_object('label','C','body','tres','is_correct',false))));
  perform public.save_item(jsonb_build_object('id',v,'section_id','00000000-0000-4000-8000-000000000101','stem','¿Nueva pregunta editada?',
    'options', jsonb_build_array(
      jsonb_build_object('label','A','body','uno','is_correct',false),
      jsonb_build_object('label','B','body','dos','is_correct',true),
      jsonb_build_object('label','C','body','tres','is_correct',false))));
  select count(*) into n from public.item_options where item_id = v and is_correct and label = 'B';
  if n <> 1 then raise exception 'FALLO: no cambió la correcta'; end if;
  begin perform public.set_item_status(v, 'retired'); raise exception 'FALLO: revisor retira';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 9) Todas las tablas públicas con RLS
do $$ declare n int; begin
  select count(*) into n from pg_tables where schemaname = 'public' and not rowsecurity;
  if n > 0 then raise exception 'FALLO: % tablas sin RLS', n; end if;
end $$;

select 'TODAS LAS PRUEBAS PASARON' as resultado;
