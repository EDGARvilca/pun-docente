<script setup lang="ts">
import type { SessionData, SessionReport } from '#shared/types'
import { KIND_LABEL, ERROR_TAGS } from '#shared/types'

definePageMeta({ middleware: ['access'] })
const route = useRoute()
const supabase = useSupabaseClient()
const toast = useToast()
const id = computed(() => String(route.params.id))

if (!/^[0-9a-f-]{36}$/i.test(id.value)) throw createError({ statusCode: 404, statusMessage: 'Sesión no encontrada' })

const { data: session, refresh } = await useAsyncData(`session-${id.value}`, async () => {
  const { data, error } = await supabase.rpc('get_session', { p_session_id: id.value } as never)
  if (error) throw createError({ statusCode: 404, statusMessage: friendlyError(error) })
  return data as unknown as SessionData
})

const current = ref(0)
const busy = ref(false)
const shownAt = ref(Date.now())
watch(current, () => { shownAt.value = Date.now() })

const timed = computed(() => session.value?.kind === 'mock' || session.value?.kind === 'diagnostic')
const reveal = computed(() => !!session.value && (!timed.value || session.value.status !== 'active'))
const item = computed(() => session.value?.items[current.value])
const answeredCount = computed(() => session.value?.items.filter(i => i.answer).length ?? 0)

// Reloj con hora del servidor (no confiamos en la hora del celular)
const remaining = ref<number | null>(null)
let timer: ReturnType<typeof setInterval> | undefined
onMounted(() => {
  const s = session.value
  if (!s?.time_limit_seconds || s.status !== 'active') return
  const offset = Date.now() - new Date(s.server_now).getTime()
  const end = new Date(s.started_at).getTime() + s.time_limit_seconds * 1000
  const tick = () => {
    remaining.value = Math.max(0, Math.round((end - (Date.now() - offset)) / 1000))
    if (remaining.value === 0) { clearInterval(timer); finish() }
  }
  tick(); timer = setInterval(tick, 1000)
})
onBeforeUnmount(() => clearInterval(timer))
const clock = computed(() => {
  if (remaining.value === null) return ''
  const m = Math.floor(remaining.value / 60), s = remaining.value % 60
  return `${m}:${String(s).padStart(2, '0')}`
})

async function answer(optionId: string) {
  if (!session.value || !item.value) return
  busy.value = true
  const { data, error } = await supabase.rpc('submit_answer', {
    p_session_id: session.value.id, p_item_id: item.value.id, p_option_id: optionId,
    p_time_ms: Math.min(Date.now() - shownAt.value, 3600000),
  } as never)
  busy.value = false
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); return }
  const res = data as unknown as { saved: boolean, expired?: boolean }
  if (res.expired) { toast.add({ title: 'Se acabó el tiempo.', color: 'warning' }); await refresh(); return }
  await refresh()
  if (timed.value && current.value < (session.value?.items.length ?? 0) - 1) current.value++
}

async function finish() {
  if (!session.value || session.value.status !== 'active') return
  busy.value = true
  const { error } = await supabase.rpc('finish_session', { p_session_id: session.value.id } as never)
  busy.value = false
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); return }
  clearInterval(timer)
  remaining.value = null
  current.value = 0
  await refresh()
}

async function tag(attemptId: string, value: string) {
  const { error } = await supabase.rpc('tag_error', { p_attempt_id: attemptId, p_tag: value } as never)
  if (error) toast.add({ title: friendlyError(error), color: 'error' })
  else toast.add({ title: 'Guardado. Lo usaremos para ajustar tu plan.', color: 'success' })
}

const report = computed<SessionReport | null>(() => session.value?.report ?? null)
</script>

<template>
  <div v-if="session" class="space-y-5">
    <header class="flex items-center justify-between gap-2 sticky top-0 bg-default/95 py-2 z-10">
      <div>
        <p class="text-sm text-muted">{{ KIND_LABEL[session.kind] }}</p>
        <p class="font-semibold tabular-nums">{{ answeredCount }} / {{ session.items.length }} respondidas</p>
      </div>
      <p v-if="clock" class="text-xl font-bold tabular-nums" :class="(remaining ?? 999) < 300 ? 'text-error' : ''" role="timer" aria-live="off">
        {{ clock }}
      </p>
    </header>

    <!-- Informe al terminar -->
    <UCard v-if="report">
      <h1 class="text-xl font-bold">Resultado: {{ report.correct }} de {{ report.total }}</h1>
      <ul class="mt-3 space-y-1">
        <li v-for="s in report.by_section" :key="s.slug" class="flex justify-between gap-2 text-sm">
          <span>{{ s.section }}</span>
          <span class="tabular-nums">{{ s.correct }}/{{ s.total }} · {{ s.points }} de {{ s.max_points }} pts</span>
        </li>
      </ul>
      <p v-if="report.avg_seconds" class="text-sm text-muted mt-2">Promedio por pregunta: {{ report.avg_seconds }} s (en la prueba real tienes unos 180 s).</p>
      <p class="text-sm mt-3">Revisa abajo cada pregunta. En las que fallaste, marca por qué: así ajustamos tu plan.</p>
    </UCard>

    <nav class="flex flex-wrap gap-1" aria-label="Preguntas de la sesión">
      <UButton v-for="(it, i) in session.items" :key="it.id" size="xs" :aria-current="i === current ? 'step' : undefined"
        :variant="i === current ? 'solid' : 'outline'"
        :color="reveal && it.answer ? (it.answer.is_correct ? 'success' : 'error') : (it.answer ? 'primary' : 'neutral')"
        @click="current = i">{{ i + 1 }}</UButton>
    </nav>

    <template v-if="item">
      <QuestionView :item="item" :reveal="reveal" :disabled="busy || session.status !== 'active'" :index="current" :total="session.items.length" @answer="answer" />

      <UFormField v-if="reveal && item.answer && !item.answer.is_correct" label="¿Por qué fallaste?">
        <USelect :model-value="(item.answer.error_tag ?? undefined) as any" :items="ERROR_TAGS.map(t => ({ label: t.label, value: t.value }))"
          placeholder="Elige un motivo" class="w-full" @update:model-value="(v: string) => tag(item!.answer!.attempt_id, v)" />
      </UFormField>

      <TutorPanel v-if="reveal && item.answer" :item-id="item.id" />

      <div class="flex gap-2">
        <UButton variant="outline" :disabled="current === 0" icon="i-lucide-chevron-left" @click="current--">Anterior</UButton>
        <div class="flex-1" />
        <UButton v-if="current < session.items.length - 1" variant="outline" trailing-icon="i-lucide-chevron-right" @click="current++">Siguiente</UButton>
      </div>
    </template>

    <div class="flex gap-2">
      <UButton v-if="session.status === 'active'" block size="lg" color="neutral" :loading="busy" @click="finish">
        {{ answeredCount < session.items.length ? 'Terminar ahora' : 'Terminar y ver resultado' }}
      </UButton>
      <UButton v-else block size="lg" to="/app">Volver a mi plan</UButton>
    </div>
  </div>
</template>
