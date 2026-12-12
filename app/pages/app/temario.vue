<script setup lang="ts">
import type { JourneyTopic } from '#shared/types'
import { masteryLevel } from '#shared/types'

definePageMeta({ middleware: ['access'], layout: 'app' })
const supabase = useSupabaseClient()
const toast = useToast()
const { journey, refresh } = useJourney()
if (!journey.value) await refresh()

const q = ref('')
const filtered = computed(() => {
  const s = q.value.trim().toLowerCase()
  return (journey.value?.topics ?? []).filter(t => !s || t.name.toLowerCase().includes(s))
})
const sections = computed(() => {
  const out: { name: string, pct: number, topics: JourneyTopic[] }[] = []
  for (const t of filtered.value) {
    let g = out.find(x => x.name === t.section)
    if (!g) { g = { name: t.section, pct: 0, topics: [] }; out.push(g) }
    g.topics.push(t); g.pct += t.exam_pct
  }
  return out
})
const evidenceColor = { 'sin datos': 'neutral', limitada: 'warning', media: 'primary', buena: 'success' } as const

const starting = ref<string | null>(null)
async function practice(t: JourneyTopic) {
  starting.value = t.id
  const { data: id, error } = await supabase.rpc('start_topic_practice', { p_topic_id: t.id } as never)
  starting.value = null
  if (error) { toast.add({ title: friendlyError(error), color: 'warning' }); return }
  await navigateTo(`/sesion/${id}`)
}
</script>

<template>
  <div class="space-y-6">
    <header class="flex flex-wrap items-end justify-between gap-3">
      <div>
        <h1 class="text-2xl font-bold">Temario de la Prueba Nacional</h1>
        <p class="text-muted text-sm">Cada tema con su peso en la prueba, tu dominio y cuánta evidencia tenemos de él.</p>
      </div>
      <UInput v-model="q" icon="i-lucide-search" placeholder="Buscar tema" aria-label="Buscar tema" class="w-full sm:w-64" />
    </header>

    <MascotaDice mood="pensando" :size="52">
      <strong>¿Qué es la evidencia?</strong> Es cuántas preguntas del tema has respondido. Con poca evidencia tu dominio es una estimación gruesa; mientras más practiques, más preciso será.
    </MascotaDice>

    <section v-for="s in sections" :key="s.name" class="space-y-2">
      <h2 class="flex items-baseline justify-between font-semibold">
        {{ s.name }} <span class="text-sm font-normal text-muted">{{ Math.round(s.pct) }}% de la prueba</span>
      </h2>
      <ul class="divide-y divide-default rounded-lg border border-default">
        <li v-for="t in s.topics" :key="t.id" class="flex flex-wrap items-center gap-3 p-3">
          <div class="flex-1 min-w-52">
            <p class="font-medium">{{ t.name }}</p>
            <div class="mt-1 flex flex-wrap items-center gap-2 text-xs text-muted">
              <span>{{ t.exam_pct }}% de la prueba</span>·
              <span>{{ t.items }} preguntas</span>·
              <UBadge size="sm" variant="subtle" :color="evidenceColor[t.evidence]">Evidencia {{ t.evidence }}</UBadge>
            </div>
            <div class="mt-2 flex items-center gap-2">
              <UProgress :model-value="t.attempts ? Math.round(t.mastery * 100) : 0" size="sm" :color="masteryLevel(t).color" class="max-w-56" :aria-label="`Dominio ${Math.round(t.mastery * 100)}%`" />
              <span class="text-xs tabular-nums">{{ t.attempts ? `${Math.round(t.mastery * 100)}% · ${masteryLevel(t).label}` : 'Sin empezar' }}</span>
            </div>
          </div>
          <UButton size="sm" variant="soft" :disabled="!t.items" :loading="starting === t.id" @click="practice(t)">
            {{ t.items ? 'Practicar' : 'Pronto' }}
          </UButton>
        </li>
      </ul>
    </section>
    <p v-if="!sections.length" class="text-muted">No hay temas que coincidan con «{{ q }}».</p>
  </div>
</template>
