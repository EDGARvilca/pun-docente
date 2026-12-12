-- =====================================================================
-- Seguridad: funciones de rol, RLS, permisos y auditoría
-- =====================================================================

-- ¿El usuario actual es staff? (security definer para no depender de RLS de staff)
create or replace function private.is_staff(p_role public.staff_role default null)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.staff s
    where s.user_id = (select auth.uid())
      and (p_role is null or s.role = p_role)
  );
$$;

-- ¿El usuario actual tiene acceso a la beta (invitación canjeada)?
create or replace function private.has_access()
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.access_granted_at is not null
  ) or private.is_staff();
$$;

grant usage on schema private to authenticated;
revoke all on all functions in schema private from public, anon;
grant execute on function private.is_staff(public.staff_role), private.has_access() to authenticated;

-- ---------------------------------------------------------------------
-- Permisos base: nada para anon; authenticated solo lo que RLS permita
-- ---------------------------------------------------------------------
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon;
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on functions from public, anon;

-- RLS en todas las tablas
do $$
declare t record;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t.tablename);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- Catálogo: lectura para usuarios autenticados; escritura solo admin
-- ---------------------------------------------------------------------
grant select on public.programs, public.program_sections, public.specialties, public.topics, public.sources to authenticated;
grant insert, update, delete on public.programs, public.program_sections, public.specialties, public.topics, public.sources to authenticated;

create policy catalog_read on public.programs for select to authenticated using (is_active or private.is_staff());
create policy catalog_read on public.program_sections for select to authenticated using (true);
create policy catalog_read on public.specialties for select to authenticated using (is_active or private.is_staff());
create policy catalog_read on public.topics for select to authenticated using (true);
create policy catalog_read on public.sources for select to authenticated using (true);

create policy catalog_admin_ins on public.programs for insert to authenticated with check (private.is_staff('admin'));
create policy catalog_admin_upd on public.programs for update to authenticated using (private.is_staff('admin')) with check (private.is_staff('admin'));
create policy catalog_admin_del on public.programs for delete to authenticated using (private.is_staff('admin'));
create policy catalog_admin_ins on public.program_sections for insert to authenticated with check (private.is_staff('admin'));
create policy catalog_admin_upd on public.program_sections for update to authenticated using (private.is_staff('admin')) with check (private.is_staff('admin'));
create policy catalog_admin_del on public.program_sections for delete to authenticated using (private.is_staff('admin'));
create policy catalog_admin_ins on public.specialties for insert to authenticated with check (private.is_staff('admin'));
create policy catalog_admin_upd on public.specialties for update to authenticated using (private.is_staff('admin')) with check (private.is_staff('admin'));
create policy catalog_admin_del on public.specialties for delete to authenticated using (private.is_staff('admin'));
create policy catalog_admin_ins on public.topics for insert to authenticated with check (private.is_staff('admin'));
create policy catalog_admin_upd on public.topics for update to authenticated using (private.is_staff('admin')) with check (private.is_staff('admin'));
create policy catalog_admin_del on public.topics for delete to authenticated using (private.is_staff('admin'));
create policy sources_staff_ins on public.sources for insert to authenticated with check (private.is_staff());
create policy sources_staff_upd on public.sources for update to authenticated using (private.is_staff()) with check (private.is_staff());
create policy sources_admin_del on public.sources for delete to authenticated using (private.is_staff('admin'));

-- ---------------------------------------------------------------------
-- Banco de preguntas: SOLO staff. Los docentes lo ven vía funciones.
-- ---------------------------------------------------------------------
grant select, insert, update, delete on public.items, public.item_options to authenticated;

create policy items_staff_read on public.items for select to authenticated using (private.is_staff());
create policy items_staff_ins on public.items for insert to authenticated
  with check (private.is_staff() and created_by = (select auth.uid()) and status in ('draft','in_review'));
create policy items_staff_upd on public.items for update to authenticated
  using (private.is_staff()) with check (private.is_staff());
create policy items_admin_del on public.items for delete to authenticated using (private.is_staff('admin'));

create policy options_staff_read on public.item_options for select to authenticated using (private.is_staff());
create policy options_staff_ins on public.item_options for insert to authenticated with check (private.is_staff());
create policy options_staff_upd on public.item_options for update to authenticated using (private.is_staff()) with check (private.is_staff());
create policy options_staff_del on public.item_options for delete to authenticated using (private.is_staff());

-- Publicar o retirar exige rol; se registra quién revisó. Un revisor no
-- puede publicar su propia pregunta (doble control), salvo un admin.
create or replace function private.items_guard()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  new.updated_at := now();
  if tg_op = 'UPDATE' then
    -- Campos que nadie cambia desde la API
    new.id := old.id;
    new.created_by := old.created_by;
    new.created_at := old.created_at;
    if new.status is distinct from old.status and new.status = 'published' then
      if not private.is_staff() then
        raise exception 'Solo el staff puede publicar' using errcode = '42501';
      end if;
      if old.created_by = (select auth.uid()) and not private.is_staff('admin') then
        raise exception 'No puedes aprobar una pregunta que tú escribiste' using errcode = '42501';
      end if;
      if (select count(*) from public.item_options o where o.item_id = new.id) < 3
         or (select count(*) from public.item_options o where o.item_id = new.id and o.is_correct) <> 1 then
        raise exception 'La pregunta necesita al menos 3 alternativas y exactamente 1 correcta' using errcode = '23514';
      end if;
      new.reviewed_by := (select auth.uid());
      new.published_at := now();
    end if;
    if (new.stem, new.context) is distinct from (old.stem, old.context) then
      new.version := old.version + 1;
    end if;
  end if;
  return new;
end $$;

create trigger items_guard before update on public.items
  for each row execute function private.items_guard();

create or replace function private.audit()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_old jsonb := case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end;
  v_new jsonb := case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end;
  v_row jsonb := coalesce(v_new, v_old);
begin
  insert into public.audit_log (actor, action, entity, entity_id, data)
  values (
    (select auth.uid()), lower(tg_op), tg_table_name,
    coalesce(v_row->>'id', v_row->>'user_id')::uuid,
    case
      when tg_table_name = 'items' and tg_op = 'UPDATE'
        then jsonb_build_object('status_from', v_old->'status', 'status_to', v_new->'status', 'version', v_new->'version')
      when tg_table_name = 'staff' then jsonb_build_object('role', v_row->'role')
      else null
    end
  );
  return null;
end $$;

create trigger items_audit after insert or update or delete on public.items
  for each row execute function private.audit();
create trigger options_audit after insert or update or delete on public.item_options
  for each row execute function private.audit();
create trigger staff_audit after insert or update or delete on public.staff
  for each row execute function private.audit();

-- ---------------------------------------------------------------------
-- Perfiles: cada quien ve y edita lo suyo (campos acotados)
-- ---------------------------------------------------------------------
grant select on public.profiles to authenticated;
grant update (display_name, region, ugel, marketing_consent) on public.profiles to authenticated;

create policy profiles_own_read on public.profiles for select to authenticated
  using (id = (select auth.uid()) or private.is_staff('admin'));
create policy profiles_own_upd on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Perfil automático al crear el usuario (sin copiar datos de más)
create or replace function private.handle_new_user()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, left(coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name'), 80))
  on conflict (id) do nothing;
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.handle_new_user();

-- ---------------------------------------------------------------------
-- Staff, invitaciones, ajustes, auditoría: lectura acotada, sin escritura directa
-- ---------------------------------------------------------------------
grant select on public.staff to authenticated;
create policy staff_read on public.staff for select to authenticated
  using (user_id = (select auth.uid()) or private.is_staff('admin'));
-- (alta de staff solo con SQL/servicio; nunca desde el cliente)

grant select on public.invitations to authenticated;
create policy invitations_admin_read on public.invitations for select to authenticated using (private.is_staff('admin'));

grant select on public.app_settings to authenticated;
create policy settings_staff_read on public.app_settings for select to authenticated using (private.is_staff('admin'));

grant select on public.audit_log to authenticated;
create policy audit_admin_read on public.audit_log for select to authenticated using (private.is_staff('admin'));

-- ---------------------------------------------------------------------
-- Datos de aprendizaje: lectura propia; escritura solo por funciones
-- ---------------------------------------------------------------------
grant select on public.enrollments, public.study_sessions, public.attempts, public.item_reviews,
  public.ai_usage, public.tutor_messages to authenticated;
grant update (exam_date, daily_minutes) on public.enrollments to authenticated;

create policy own_read on public.enrollments for select to authenticated using (user_id = (select auth.uid()));
create policy own_upd on public.enrollments for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy own_read on public.study_sessions for select to authenticated using (user_id = (select auth.uid()));
create policy own_read on public.attempts for select to authenticated using (user_id = (select auth.uid()));
create policy own_read on public.item_reviews for select to authenticated using (user_id = (select auth.uid()));
create policy own_read on public.ai_usage for select to authenticated using (user_id = (select auth.uid()));
create policy own_read on public.tutor_messages for select to authenticated using (user_id = (select auth.uid()));
