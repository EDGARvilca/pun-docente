import { z } from 'zod'

// Validación de la entrada del tutor (compartida cliente/servidor)
export const tutorRequestSchema = z.object({
  itemId: z.string().uuid(),
  messages: z.array(z.object({
    role: z.enum(['user', 'assistant']),
    content: z.string().trim().min(1).max(4000),
  })).min(1).max(8)
    .refine(m => m[m.length - 1]?.role === 'user', 'El último mensaje debe ser del usuario')
    .refine(m => m.filter(x => x.role === 'user').every(x => x.content.length <= 1000), 'Mensaje demasiado largo'),
})
export type TutorRequest = z.infer<typeof tutorRequestSchema>

// Chat general con Yachi (sin pregunta asociada)
export const chatRequestSchema = z.object({
  messages: z.array(z.object({
    role: z.enum(['user', 'assistant']),
    content: z.string().trim().min(1).max(6000),
  })).min(1).max(12)
    .refine(m => m[0]?.role === 'user' && m[m.length - 1]?.role === 'user', 'Debe empezar y terminar con el usuario')
    .refine(m => m.filter(x => x.role === 'user').every(x => x.content.length <= 1000), 'Mensaje demasiado largo'),
})
