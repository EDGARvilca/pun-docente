import { serverSupabaseClient } from '#supabase/server'
import { chatRequestSchema } from '#shared/tutor'
import type { ChatMsg } from '../utils/ai'

// Chat general con Yachi. Recibe como contexto el temario y el dominio por tema
// (datos de estudio, sin datos personales) para sugerir qué estudiar.
export default defineEventHandler(async (event) => {
  assertSameOrigin(event)
  const user = await requireUser(event)
  if (!useRuntimeConfig(event).aiApiKey) throw createError({ statusCode: 503, statusMessage: 'Yachi aún no está configurada.' })

  const parsed = chatRequestSchema.safeParse(await readBody(event).catch(() => null))
  if (!parsed.success) throw createError({ statusCode: 400, statusMessage: 'Solicitud inválida' })
  const { messages } = parsed.data

  const supabase = await serverSupabaseClient(event)
  const j = await supabase.rpc('my_journey')
  if (j.error) throw createError({ statusCode: 403, statusMessage: j.error.message.slice(0, 160) })
  const journey = j.data as unknown as { daily_minutes: number, topics: { name: string, section: string, exam_pct: number, attempts: number, mastery: number }[] }
  const temario = journey.topics.map(t =>
    `- ${t.name} (${t.section}, ${t.exam_pct}% de la prueba): ${t.attempts ? `dominio estimado ${Math.round(t.mastery * 100)}% con ${t.attempts} respuestas` : 'sin empezar'}`).join('\n')

  const system = `${YACHI_PERSONA}

Modo: conversación libre de estudio. El docente prepara la Prueba Nacional, especialidad Secundaria Ciencia y Tecnología. La prueba tiene Habilidades Generales (comprensión lectora y razonamiento lógico) y Conocimientos pedagógicos de la especialidad, con casos de aula.

<temario_y_progreso>
${temario}
Meta diaria: ${journey.daily_minutes} minutos.
</temario_y_progreso>

- Si dice "tengo 10 minutos" o pide qué estudiar, recomienda UN tema (el de más peso con menor dominio) y explica en 3 pasos qué hacer; sugiere usar el botón de práctica de ese tema en "Mi plan".
- Si pide que le enseñes un tema, da una mini lección: idea clave, ejemplo de aula de CyT, error común y una pregunta de comprobación.
- Si pide "ponme a prueba", plantea UNA pregunta tipo caso con 3 alternativas (A, B, C) y espera su respuesta antes de corregir.`

  return streamTutorReply(event, {
    userId: user.sub, itemId: null, system, messages: messages as ChatMsg[],
    lastUser: messages[messages.length - 1]!.content,
  })
})
