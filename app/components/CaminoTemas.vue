<script setup lang="ts">
import type { JourneyTopic } from '#shared/types'
import { masteryLevel } from '#shared/types'
// Camino de estudio: un nodo por tema, en zigzag, agrupado por sección.
const props = defineProps<{ topics: JourneyTopic[], nextId: string | null, loadingId: string | null }>()
const emit = defineEmits<{ start: [topicId: string] }>()

const groups = computed(() => {
  const out: { section: string, topics: JourneyTopic[] }[] = []
  for (const t of props.topics) {
    const g = out.find(x => x.section === t.section) ?? out[out.push({ section: t.section, topics: [] }) - 1]!
    g.topics.push(t)
  }
  return out
})
const offsets = ['sm:ml-0', 'sm:ml-16', 'sm:ml-28', 'sm:ml-16']
const ring = (t: JourneyTopic) => `conic-gradient(var(--ui-primary) ${t.attempts ? Math.round(t.mastery * 100) : 0}%, var(--ui-bg-accented) 0)`
</script>

<template>
  <div class="space-y-8">
    <section v-for="g in groups" :key="g.section">
      <h3 class="text-xs font-semibold uppercase tracking-wide text-muted mb-3">{{ g.section }}</h3>
      <ol class="relative space-y-5 before:absolute before:left-8 before:top-4 before:bottom-4 before:border-l-2 before:border-dashed before:border-accented sm:before:hidden">
        <li v-for="(t, i) in g.topics" :key="t.id" class="relative flex items-center gap-4" :class="offsets[i % 4]">
          <button type="button" class="relative grid place-items-center size-16 rounded-full p-1 shrink-0 transition-transform hover:scale-105 focus-visible:outline-2 focus-visible:outline-primary disabled:opacity-50 disabled:hover:scale-100"
            :style="{ background: ring(t) }" :disabled="!t.items || !!loadingId"
            :aria-label="`Practicar ${t.name}`" @click="emit('start', t.id)">
            <span class="grid place-items-center size-full rounded-full bg-default">
              <UIcon v-if="loadingId === t.id" name="i-lucide-loader-circle" class="size-6 animate-spin text-primary" />
              <UIcon v-else-if="masteryLevel(t).step === 3" name="i-lucide-star" class="size-6 text-success" />
              <UIcon v-else-if="t.id === nextId" name="i-lucide-play" class="size-6 text-primary" />
              <UIcon v-else-if="!t.items" name="i-lucide-lock" class="size-5 text-muted" />
              <span v-else-if="t.attempts" class="text-sm font-bold tabular-nums">{{ Math.round(t.mastery * 100) }}%</span>
              <UIcon v-else name="i-lucide-sprout" class="size-6 text-muted" />
            </span>
            <span v-if="t.id === nextId" class="absolute -top-2 -right-2 rounded-full bg-primary px-1.5 text-[10px] font-bold text-inverted">AHORA</span>
          </button>
          <div class="min-w-0">
            <p class="font-medium leading-tight">{{ t.name }}</p>
            <p class="text-xs text-muted">
              {{ t.exam_pct }}% de la prueba ·
              <template v-if="t.items">{{ masteryLevel(t).label }}</template>
              <template v-else>Pronto</template>
            </p>
          </div>
        </li>
      </ol>
    </section>
  </div>
</template>
