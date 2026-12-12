import type { H3Event } from 'h3'

// Defensa CSRF adicional a SameSite=Lax: el Origin debe ser el propio sitio.
export function assertSameOrigin(event: H3Event) {
  const origin = getRequestHeader(event, 'origin')
  const host = getRequestHeader(event, 'x-forwarded-host') || getRequestHeader(event, 'host')
  if (!origin || !host) throw createError({ statusCode: 403, statusMessage: 'Origen no permitido' })
  let originHost: string
  try { originHost = new URL(origin).host } catch { throw createError({ statusCode: 403, statusMessage: 'Origen no permitido' }) }
  if (originHost !== host) throw createError({ statusCode: 403, statusMessage: 'Origen no permitido' })
}

export async function requireUser(event: H3Event) {
  const { serverSupabaseUser } = await import('#supabase/server')
  const user = await serverSupabaseUser(event)
  if (!user?.sub) throw createError({ statusCode: 401, statusMessage: 'Inicia sesión para continuar' })
  return user
}
