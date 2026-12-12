<script setup lang="ts">
import type { ProjectedScore, SessionData } from '#shared/types'
import { KIND_LABEL } from '#shared/types'

definePageMeta({ middleware: ['access'] })
const supabase = useSupabaseClient()
const toast = useToast()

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

const starting = ref<string | null>(null)
async function start(kind: SessionData['kind']) {
  starting.value = kind
  const { data: id, error } = await supabase.rpc('start_session', { p_kind: kind } as never)
  starting.value = null
  if (error) { toast.add({ title: friendlyError(error), color: 'warning' }); await refresh(); return }
  await navigateTo(`/sesion/${id}`)
}
</script>

<template>
  <div v-if="data" class="space-y-6">
    <header>
      <p class="text-sm text-muted">{{ data.enrollment?.specialty }}</p>
      <h1 class="text-2xl font-bold">
        <template v-if="data.enrollment && data.enrollment.days_left > 0">Faltan {{ data.enrollment.days_left }} días</template>
        <template v-else>Tu plan</template>
      </h1>
      <p class="text-muted">Hoy respondiste {{ data.answered_today }} preguntas.</p>
    </header>

    <UCard v-if="!data.has_diagnostic" class="ring-2 ring-primary">
      <h2 class="font-semibold">Empieza por el diagnóstico</h2>
      <p class="text-sm text-muted mt-1">20 preguntas, hasta 40 minutos. Te da tu primer puntaje proyectado y tus temas débiles.</p>
      <UButton class="mt-3" size="lg" block :loading="starting === 'diagnostic'" @click="start('diagnostic')">Hacer diagnóstico</UButton>
    </UCard>

    <div class="grid gap-3 sm:grid-cols-3">
      <UButton size="xl" block icon="i-lucide-brain" :loading="starting === 'practice'" @click="start('practice')">Practicar 10 casos</UButton>
      <UButton size="xl" block icon="i-lucide-rotate-ccw" variant="soft" :disabled="data.due_reviews === 0" :loading="starting === 'review'" @click="start('review')">
        Repasar ({{ data.due_reviews }})
      </UButton>
      <UButton size="xl" block icon="i-lucide-timer" variant="outline" :loading="starting === 'mock'" @click="start('mock')">Simulacro 75 min</UButton>
    </div>

    <ScoreCard v-if="data.score" :score="data.score" />

    <section v-if="data.recent.length">
      <h2 class="font-semibold mb-2">Últimas sesiones</h2>
      <ul class="divide-y divide-default">
        <li v-for="s in data.recent" :key="s.id">
          <NuxtLink :to="`/sesion/${s.id}`" class="flex justify-between py-2 hover:underline">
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
</template>
