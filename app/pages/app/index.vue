<script setup lang="ts">
import type { ProjectedScore, SessionData, JourneyTopic } from '#shared/types'
import { KIND_LABEL } from '#shared/types'

definePageMeta({ middleware: ['access'], layout: 'app' })
const supabase = useSupabaseClient()
const toast = useToast()
const { journey } = useJourney()

interface Dashboard {
  enrollment: { program: string, specialty: string, exam_date: string, days_left: number, daily_minutes: number } | null
  due_reviews: number
  answered_today: number
  has_diagnostic: boolean
  score: ProjectedScore | null
  recent: Pick<SessionData, 'id' | 'kind' | 'status' | 'started_at' | 'report'>[]
}

const { data, refresh } = await useAsyncData('dashboard', async () => {
  const { data, error } = await supabase.rpc('dashboard')
  if (error) throw createError({ statusMessage: friendlyError(error) })
  return data as unknown as Dashboard
})

// Siguiente tema: el que más puntos puede sumar (peso en la prueba × lo que falta dominar)
const next = computed<JourneyTopic | null>(() => {
  const ts = (journey.value?.topics ?? []).filter(t => t.items > 0)
  return ts.sort((a, b) => b.exam_pct * (1 - b.mastery) - a.exam_pct * (1 - a.mastery))[0] ?? null
})

const greeting = computed(() => {
  const d = data.value
  if (!d) return ''
  const h = new Date().getHours()
  const hola = h < 12 ? 'Buenos días' : h < 19 ? 'Buenas tardes' : 'Buenas noches'
  if (!d.has_diagnostic) return `${hola}. Soy Yachi y te acompaño hasta la Prueba Nacional. Empecemos con un diagnóstico corto para saber desde dónde partes.`
  const dias = d.enrollment && d.enrollment.days_left > 0 ? `Faltan ${d.enrollment.days_left} días. ` : ''
  if (journey.value && journey.value.minutes_today >= journey.value.daily_minutes) return `${hola}. ¡Ya cumpliste tu meta de hoy! ${dias}Si quieres, un repaso rápido y listo.`
  return `${hola}. ${dias}Hoy te propongo reforzar «${next.value?.name ?? 'tu tema más débil'}». Unos minutos bastan.`
})

const tab = ref('aprender')
const tabs = [
  { label: 'Aprender', value: 'aprender', icon: 'i-lucide-route' },
  { label: 'Evaluar', value: 'evaluar', icon: 'i-lucide-clipboard-check' },
  { label: 'Repaso', value: 'repaso', icon: 'i-lucide-rotate-ccw' },
]

const starting = ref<string | null>(null)
async function start(kind: SessionData['kind'], topicId?: string) {
  starting.value = topicId ?? kind
  const { data: id, error } = topicId
    ? await supabase.rpc('start_topic_practice', { p_topic_id: topicId } as never)
    : await supabase.rpc('start_session', { p_kind: kind } as never)
  starting.value = null
  if (error) { toast.add({ title: friendlyError(error), color: 'warning' }); await refresh(); return }
  await navigateTo(`/sesion/${id}`)
}
</script>

<template>
  <div v-if="data" class="space-y-6">
    <MascotaDice :mood="data.has_diagnostic ? 'feliz' : 'animando'" :size="72">
      <p>{{ greeting }}</p>
    </MascotaDice>

    <!-- Retomar: tarjeta dentro de la página, no un modal -->
    <UCard v-if="journey?.active_session" class="ring-1 ring-primary/40">
      <div class="flex flex-wrap items-center gap-3">
        <UIcon name="i-lucide-history" class="size-6 text-primary" />
        <div class="flex-1 min-w-40">
          <p class="font-semibold">Retoma donde te quedaste</p>
          <p class="text-sm text-muted">{{ KIND_LABEL[journey.active_session.kind] }} · {{ journey.active_session.answered }} de {{ journey.active_session.total }}. Sin presión.</p>
          <UProgress :model-value="Math.round(100 * journey.active_session.answered / journey.active_session.total)" size="sm" class="mt-2" />
        </div>
        <UButton :to="`/sesion/${journey.active_session.id}`" trailing-icon="i-lucide-arrow-right">Continuar</UButton>
      </div>
    </UCard>

    <div class="grid gap-6 lg:grid-cols-[1fr_18rem]">
      <div class="min-w-0 space-y-5">
        <UTabs v-model="tab" :items="tabs" :content="false" class="w-full" />

        <!-- APRENDER -->
        <div v-if="tab === 'aprender'" class="space-y-6">
          <UCard v-if="!data.has_diagnostic" class="ring-2 ring-primary">
            <h2 class="font-semibold">Primer paso: diagnóstico</h2>
            <p class="text-sm text-muted mt-1">20 preguntas, hasta 40 minutos. Te da tu primer puntaje y te dice qué temas priorizar.</p>
            <UButton class="mt-3" size="lg" :loading="starting === 'diagnostic'" @click="start('diagnostic')">Hacer diagnóstico</UButton>
          </UCard>
          <UCard v-else-if="next">
            <p class="text-xs font-semibold uppercase tracking-wide text-primary">Siguiente en tu plan</p>
            <h2 class="text-lg font-semibold mt-1">{{ next.name }}</h2>
            <p class="text-sm text-muted">{{ next.section }} · {{ next.exam_pct }}% de la prueba · 10 casos</p>
            <UButton class="mt-3" size="lg" trailing-icon="i-lucide-arrow-right" :loading="starting === next.id" @click="start('practice', next.id)">Continuar</UButton>
          </UCard>
          <CaminoTemas v-if="journey" :topics="journey.topics" :next-id="next?.id ?? null" :loading-id="starting" @start="id => start('practice', id)" />
        </div>

        <!-- EVALUAR -->
        <div v-else-if="tab === 'evaluar'" class="grid gap-4 sm:grid-cols-2">
          <UCard>
            <UIcon name="i-lucide-timer" class="size-6 text-primary" />
            <h2 class="font-semibold mt-2">Simulacro completo</h2>
            <p class="text-sm text-muted mt-1">Como el día de la prueba: cronometrado, sin ver respuestas hasta el final.</p>
            <UButton class="mt-3" block :loading="starting === 'mock'" @click="start('mock')">Empezar simulacro</UButton>
          </UCard>
          <UCard>
            <UIcon name="i-lucide-target" class="size-6 text-primary" />
            <h2 class="font-semibold mt-2">Mejorar mi tema más débil</h2>
            <p class="text-sm text-muted mt-1">10 casos de «{{ next?.name ?? '…' }}», donde más puntos puedes ganar.</p>
            <UButton class="mt-3" block variant="soft" :disabled="!next" :loading="!!next && starting === next.id" @click="next && start('practice', next.id)">Practicar</UButton>
          </UCard>
          <UCard>
            <UIcon name="i-lucide-stethoscope" class="size-6 text-primary" />
            <h2 class="font-semibold mt-2">Diagnóstico</h2>
            <p class="text-sm text-muted mt-1">20 preguntas para recalibrar tu puntaje estimado.</p>
            <UButton class="mt-3" block variant="outline" :loading="starting === 'diagnostic'" @click="start('diagnostic')">{{ data.has_diagnostic ? 'Repetir diagnóstico' : 'Hacer diagnóstico' }}</UButton>
          </UCard>
          <UCard>
            <UIcon name="i-lucide-shuffle" class="size-6 text-primary" />
            <h2 class="font-semibold mt-2">Práctica mixta</h2>
            <p class="text-sm text-muted mt-1">10 casos variados: primero los pendientes y los que fallaste.</p>
            <UButton class="mt-3" block variant="outline" :loading="starting === 'practice'" @click="start('practice')">Practicar</UButton>
          </UCard>
        </div>

        <!-- REPASO -->
        <div v-else class="grid gap-4 sm:grid-cols-2">
          <UCard :class="data.due_reviews ? 'ring-1 ring-primary/40' : ''">
            <UIcon name="i-lucide-zap" class="size-6 text-amber-500" />
            <h2 class="font-semibold mt-2">Repaso de alto impacto</h2>
            <p class="text-sm text-muted mt-1">
              <template v-if="data.due_reviews">{{ data.due_reviews }} preguntas que estás por olvidar. Repasarlas hoy las fija en tu memoria.</template>
              <template v-else>No tienes repasos pendientes. Vuelve mañana o practica algo nuevo.</template>
            </p>
            <UButton class="mt-3" block :disabled="!data.due_reviews" :loading="starting === 'review'" @click="start('review')">Repasar ahora</UButton>
          </UCard>
          <UCard>
            <UIcon name="i-lucide-blend" class="size-6 text-primary" />
            <h2 class="font-semibold mt-2">Repaso mixto</h2>
            <p class="text-sm text-muted mt-1">Mezcla lo que fallaste hace poco con lo que acertaste hace tiempo.</p>
            <UButton class="mt-3" block variant="soft" :loading="starting === 'practice'" @click="start('practice')">Empezar</UButton>
          </UCard>
          <section v-if="data.recent.length" class="sm:col-span-2">
            <h2 class="font-semibold mb-2">Tus últimas sesiones</h2>
            <ul class="divide-y divide-default rounded-lg border border-default">
              <li v-for="s in data.recent" :key="s.id">
                <NuxtLink :to="`/sesion/${s.id}`" class="flex justify-between px-3 py-2 hover:bg-elevated">
                  <span>{{ KIND_LABEL[s.kind] }} · {{ new Date(s.started_at).toLocaleDateString('es-PE') }}</span>
                  <span class="text-muted tabular-nums">
                    <template v-if="s.report">{{ s.report.correct }}/{{ s.report.total }}</template>
                    <template v-else>{{ s.status === 'active' ? 'En curso' : 'Sin terminar' }}</template>
                  </span>
                </NuxtLink>
              </li>
            </ul>
          </section>
        </div>
      </div>

      <!-- Columna derecha: puntaje y semana -->
      <aside class="space-y-4">
        <ScoreCard v-if="data.score" :score="data.score" compact />
        <UCard v-if="journey">
          <h2 class="font-semibold text-sm">Tu semana</h2>
          <div class="mt-3 flex items-end justify-between gap-1 h-20" role="img"
            :aria-label="`Minutos por día: ${journey.week.map(w => w.minutes).join(', ')}`">
            <div v-for="w in journey.week" :key="w.day" class="flex flex-1 flex-col items-center gap-1">
              <div class="w-full rounded-t bg-primary/80" :style="{ height: `${Math.max(4, Math.min(64, (w.minutes / Math.max(1, journey.daily_minutes)) * 64))}px` }"
                :class="w.minutes ? '' : 'bg-accented'" />
              <span class="text-[10px] text-muted">{{ new Date(w.day + 'T12:00:00').toLocaleDateString('es-PE', { weekday: 'narrow' }) }}</span>
            </div>
          </div>
          <p class="text-xs text-muted mt-2">Meta diaria: {{ journey.daily_minutes }} min.</p>
        </UCard>
      </aside>
    </div>
  </div>
</template>
