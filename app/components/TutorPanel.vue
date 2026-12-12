<script setup lang="ts">
// Tutor IA sobre una pregunta ya respondida. Streaming de texto plano.
const props = defineProps<{ itemId: string }>()
const toast = useToast()
const open = ref(false)
const input = ref('')
const loading = ref(false)
const messages = ref<{ role: 'user' | 'assistant', content: string }[]>([])
const remaining = ref<number | null>(null)

const quick = ['¿Por qué mi respuesta no es correcta?', 'Explícamelo con otro ejemplo de aula', '¿Qué dice el documento oficial sobre esto?']

watch(() => props.itemId, () => { messages.value = []; open.value = false })

async function ask(text: string) {
  const q = text.trim()
  if (!q || loading.value) return
  if (q.length > 1000) { toast.add({ title: 'Tu pregunta es muy larga (máximo 1000 caracteres).', color: 'warning' }); return }
  messages.value.push({ role: 'user', content: q })
  input.value = ''
  loading.value = true
  const answer = { role: 'assistant' as const, content: '' }
  messages.value.push(answer)
  try {
    const res = await fetch('/api/tutor', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ itemId: props.itemId, messages: messages.value.slice(0, -1).slice(-8) }),
    })
    if (!res.ok || !res.body) {
      const err = await res.json().catch(() => ({}))
      throw new Error(err.statusMessage || 'El tutor no está disponible ahora.')
    }
    remaining.value = Number(res.headers.get('x-ai-remaining') ?? '') || null
    const reader = res.body.getReader()
    const decoder = new TextDecoder()
    while (true) {
      const { value, done } = await reader.read()
      if (done) break
      answer.content += decoder.decode(value, { stream: true })
      messages.value = [...messages.value]
    }
  } catch (e) {
    messages.value.pop()
    toast.add({ title: friendlyError(e), color: 'warning' })
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <div class="rounded-md border border-default">
    <UButton block variant="ghost" icon="i-lucide-message-circle-question" :aria-expanded="open" @click="open = !open">
      Pregúntale al tutor
    </UButton>
    <div v-if="open" class="p-3 space-y-3">
      <div aria-live="polite" class="space-y-3">
        <p v-for="(m, i) in messages" :key="i" class="whitespace-pre-line rounded-md p-3"
          :class="m.role === 'user' ? 'bg-primary/10 ml-8' : 'bg-elevated mr-8'">{{ m.content || '…' }}</p>
      </div>
      <div v-if="!messages.length" class="flex flex-wrap gap-2">
        <UButton v-for="q in quick" :key="q" size="sm" variant="soft" @click="ask(q)">{{ q }}</UButton>
      </div>
      <form class="flex gap-2" @submit.prevent="ask(input)">
        <UInput v-model="input" maxlength="1000" placeholder="Escribe tu duda" class="flex-1" aria-label="Tu pregunta al tutor" />
        <UButton type="submit" :loading="loading" icon="i-lucide-send" aria-label="Enviar" />
      </form>
      <p class="text-xs text-muted">
        El tutor puede equivocarse; contrasta con la fuente citada.
        <template v-if="remaining !== null"> Te quedan {{ remaining }} consultas hoy.</template>
      </p>
    </div>
  </div>
</template>
