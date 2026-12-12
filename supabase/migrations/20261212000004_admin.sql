-- =====================================================================
-- Estudio de contenido: guardar pregunta con alternativas de forma atómica
-- =====================================================================
create or replace function public.save_item(p jsonb)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_id uuid := nullif(p->>'id', '')::uuid;
  v_opt jsonb;
  v_correct int;
  v_status public.item_status;
begin
  if not private.is_staff() then raise exception 'Solo el equipo de contenido' using errcode = '42501'; end if;
  if jsonb_typeof(p->'options') <> 'array' or jsonb_array_length(p->'options') not between 3 and 4 then
    raise exception 'La pregunta debe tener 3 o 4 alternativas' using errcode = '22023';
  end if;
  select count(*) into v_correct from jsonb_array_elements(p->'options') o where (o->>'is_correct')::boolean;
  if v_correct <> 1 then raise exception 'Marca exactamente una alternativa correcta' using errcode = '22023'; end if;

  if v_id is null then
    insert into public.items (program_id, section_id, specialty_id, topic_id, source_id, source_ref,
                              context, stem, difficulty, status, created_by)
    values ((p->>'program_id')::uuid, (p->>'section_id')::uuid, nullif(p->>'specialty_id','')::uuid,
            nullif(p->>'topic_id','')::uuid, nullif(p->>'source_id','')::uuid, nullif(p->>'source_ref',''),
            nullif(p->>'context',''), p->>'stem', coalesce((p->>'difficulty')::smallint, 2), 'draft', v_uid)
    returning id into v_id;
  else
    select status into v_status from public.items where id = v_id for update;
    if v_status is null then raise exception 'Pregunta no encontrada' using errcode = 'P0002'; end if;
    -- Editar una publicada la devuelve a revisión (doble control)
    update public.items set
      section_id = (p->>'section_id')::uuid, specialty_id = nullif(p->>'specialty_id','')::uuid,
      topic_id = nullif(p->>'topic_id','')::uuid, source_id = nullif(p->>'source_id','')::uuid,
      source_ref = nullif(p->>'source_ref',''), context = nullif(p->>'context',''), stem = p->>'stem',
      difficulty = coalesce((p->>'difficulty')::smallint, 2),
      status = case when v_status = 'published' then 'in_review'::public.item_status else status end
    where id = v_id;
  end if;

  -- Alternativas: primero se quita la marca de correcta para no chocar con el índice único
  update public.item_options set is_correct = false where item_id = v_id;
  delete from public.item_options
   where item_id = v_id and label not in (select o->>'label' from jsonb_array_elements(p->'options') o);
  for v_opt in select * from jsonb_array_elements(p->'options') loop
    insert into public.item_options (item_id, label, body, is_correct, explanation, error_type)
    values (v_id, v_opt->>'label', v_opt->>'body', false, nullif(v_opt->>'explanation',''), nullif(v_opt->>'error_type',''))
    on conflict (item_id, label) do update set body = excluded.body, explanation = excluded.explanation,
      error_type = excluded.error_type;
  end loop;
  update public.item_options set is_correct = true
   where item_id = v_id and label = (select o->>'label' from jsonb_array_elements(p->'options') o
                                       where (o->>'is_correct')::boolean limit 1);
  return v_id;
end $$;

create or replace function public.set_item_status(p_item_id uuid, p_status public.item_status)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not private.is_staff() then raise exception 'Solo el equipo de contenido' using errcode = '42501'; end if;
  if p_status = 'retired' and not private.is_staff('admin') then
    raise exception 'Solo un administrador puede retirar preguntas' using errcode = '42501';
  end if;
  -- El trigger items_guard valida la publicación (doble control y alternativas)
  update public.items set status = p_status where id = p_item_id;
  if not found then raise exception 'Pregunta no encontrada' using errcode = 'P0002'; end if;
end $$;

revoke all on function public.save_item(jsonb), public.set_item_status(uuid, public.item_status) from public, anon;
grant execute on function public.save_item(jsonb), public.set_item_status(uuid, public.item_status) to authenticated;
