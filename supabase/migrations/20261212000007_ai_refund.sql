-- Devuelve una consulta de IA cuando el proveedor falló sin responder nada.
-- Solo la llama el servidor (service_role).
create or replace function public.ai_refund(p_user_id uuid)
returns void language sql security definer set search_path = ''
as $$
  update public.ai_usage
     set requests = greatest(requests - 1, 0)
   where user_id = p_user_id and day = (now() at time zone 'America/Lima')::date;
$$;
revoke all on function public.ai_refund(uuid) from public, anon, authenticated;
grant execute on function public.ai_refund(uuid) to service_role;
