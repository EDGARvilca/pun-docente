// Mensaje legible para el docente a partir de un error de Supabase/fetch.
// Los errores de nuestras funciones SQL ya vienen redactados en español.
export function friendlyError(err: unknown): string {
  const e = err as { message?: string, code?: string, statusMessage?: string, data?: { statusMessage?: string } }
  const msg = e?.data?.statusMessage || e?.statusMessage || e?.message || ''
  if (!msg) return 'Ocurrió un error. Inténtalo de nuevo.'
  if (/JWT|session|auth/i.test(msg)) return 'Tu sesión expiró. Vuelve a ingresar.'
  if (/fetch|network/i.test(msg)) return 'Sin conexión. Revisa tu internet e inténtalo de nuevo.'
  // Evita mostrar detalles técnicos largos
  return msg.length > 160 ? 'Ocurrió un error. Inténtalo de nuevo.' : msg
}
