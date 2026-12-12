// Estado de acceso del usuario actual (perfil, rol y matrícula).
// La autorización real la hace la BD (RLS y funciones); esto solo decide la navegación.
export interface AccessState {
  hasAccess: boolean
  termsOk: boolean
  isStaff: boolean
  isAdmin: boolean
  enrolled: boolean
  displayName: string | null
}

export function useAccess() {
  const supabase = useSupabaseClient()
  const user = useSupabaseUser()
  const config = useRuntimeConfig()
  const state = useState<AccessState | null>('access', () => null)

  async function load(force = false): Promise<AccessState | null> {
    if (!user.value) { state.value = null; return null }
    if (state.value && !force) return state.value
    const uid = user.value.sub
    const [profile, staff, enrollment] = await Promise.all([
      supabase.from('profiles').select('display_name, access_granted_at, terms_version').eq('id', uid).maybeSingle(),
      supabase.from('staff').select('role').eq('user_id', uid).maybeSingle(),
      supabase.from('enrollments').select('id').eq('user_id', uid).limit(1),
    ])
    const role = (staff.data as { role?: string } | null)?.role
    const p = profile.data as { display_name: string | null, access_granted_at: string | null, terms_version: string | null } | null
    state.value = {
      hasAccess: !!p?.access_granted_at || !!role,
      termsOk: p?.terms_version === config.public.termsVersion,
      isStaff: !!role,
      isAdmin: role === 'admin',
      enrolled: (enrollment.data?.length ?? 0) > 0,
      displayName: p?.display_name ?? null,
    }
    return state.value
  }

  function reset() { state.value = null }

  return { state, load, reset }
}
