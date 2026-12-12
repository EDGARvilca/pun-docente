// Conversación en streaming con Yachi (texto plano). Sirve para el chat
// general (/api/chat) y para explicar una pregunta (/api/tutor).
export function useYachiChat(endpoint: '/api/chat' | '/api/tutor', extra: () => Record<string, unknown> = () => ({}), maxHistory = 8) {
  const toast = useToast()
  const messages = ref<{ role: 'user' | 'assistant', content: string }[]>([])
  const loading = ref(false)
  const remaining = ref<number | null>(null)

  async function ask(text: string) {
    const q = text.trim()
    if (!q || loading.value) return
    if (q.length > 1000) { toast.add({ title: 'Tu mensaje es muy largo (máximo 1000 caracteres).', color: 'warning' }); return }
    messages.value.push({ role: 'user', content: q })
    loading.value = true
    const answer = reactive({ role: 'assistant' as const, content: '' })
    messages.value.push(answer)
    try {
      let history = messages.value.slice(0, -1).slice(-maxHistory)
      while (history.length && history[0]!.role !== 'user') history = history.slice(1)
      const res = await fetch(endpoint, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ ...extra(), messages: history }),
      })
      if (!res.ok || !res.body) {
        const err = await res.json().catch(() => ({}))
        throw new Error(err.statusMessage || 'Yachi no está disponible ahora.')
      }
      const r = res.headers.get('x-ai-remaining')
      remaining.value = r === null ? null : Number(r)
      const reader = res.body.getReader()
      const decoder = new TextDecoder()
      while (true) {
        const { value, done } = await reader.read()
        if (done) break
        answer.content += decoder.decode(value, { stream: true })
      }
    } catch (e) {
      messages.value.splice(-2, 2)
      toast.add({ title: friendlyError(e), color: 'warning' })
    } finally {
      loading.value = false
    }
  }
  function reset() { messages.value = [] }
  return { messages, loading, remaining, ask, reset }
}
