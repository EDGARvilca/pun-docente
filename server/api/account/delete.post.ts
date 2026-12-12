import { serverSupabaseServiceRole } from '#supabase/server'
import { z } from 'zod'

// Derecho de cancelación (Ley 29733): borra la cuenta y, en cascada, todos sus datos.
export default defineEventHandler(async (event) => {
  assertSameOrigin(event)
  const user = await requireUser(event)
  const body = z.object({ confirm: z.literal('ELIMINAR') }).safeParse(await readBody(event).catch(() => null))
  if (!body.success) throw createError({ statusCode: 400, statusMessage: 'Escribe ELIMINAR para confirmar' })

  const admin = serverSupabaseServiceRole(event)
  const { error } = await admin.auth.admin.deleteUser(user.sub)
  if (error) {
    console.error('delete user failed', error.status)
    throw createError({ statusCode: 500, statusMessage: 'No pudimos eliminar tu cuenta. Escríbenos a soporte.' })
  }
  return { ok: true }
})
