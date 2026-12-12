import { serverSupabaseClient } from '#supabase/server'
import { tutorRequestSchema } from '#shared/tutor'
import type { ChatMsg } from '../utils/ai'

// Yachi explica UNA pregunta ya respondida (nunca durante un simulacro en curso).
const SYSTEM = `${YACHI_PERSONA}

Modo: explicar una pregunta que el docente ya respondió. Recibirás la pregunta, sus alternativas, cuál es la correcta, la explicación de cada una y la fuente oficial dentro de <pregunta>.
- Explica el criterio pedagógico: por qué la correcta cumple lo que pide el caso y por qué el distractor elegido falla.
- Si te piden "más simple", usa una analogía cotidiana. Si te piden "una regla para recordarlo", da una mnemotecnia corta.
- Cita la fuente que viene con la pregunta cuando ayude.`

export default defineEventHandler(async (event) => {
  assertSameOrigin(event)
  const user = await requireUser(event)
  if (!useRuntimeConfig(event).aiApiKey) throw createError({ statusCode: 503, statusMessage: 'El tutor aún no está configurado.' })

  const parsed = tutorRequestSchema.safeParse(await readBody(event).catch(() => null))
  if (!parsed.success) throw createError({ statusCode: 400, statusMessage: 'Solicitud inválida' })
  const { itemId, messages } = parsed.data

  // Contexto solo si ya respondió la pregunta (la BD lo verifica con la sesión del usuario)
  const supabase = await serverSupabaseClient(event)
  const ctx = await supabase.rpc('tutor_item_context', { p_item_id: itemId } as never)
  if (ctx.error) throw createError({ statusCode: 403, statusMessage: ctx.error.message.slice(0, 160) })

  const question = `<pregunta>\n${JSON.stringify(ctx.data)}\n</pregunta>`
  const apiMessages: ChatMsg[] = messages.map((m, i) => ({
    role: m.role,
    content: i === 0 && m.role === 'user' ? `${question}\n\n${m.content}` : m.content,
  }))
  if (apiMessages[0]?.role !== 'user') apiMessages.unshift({ role: 'user', content: question })

  return streamTutorReply(event, {
    userId: user.sub, itemId, system: SYSTEM, messages: apiMessages,
    lastUser: messages[messages.length - 1]!.content,
  })
})
