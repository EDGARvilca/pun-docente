<script setup lang="ts">
import type { ProjectedScore } from '#shared/types'
const props = defineProps<{ score: ProjectedScore, compact?: boolean }>()
const pct = (v: number) => `${Math.max(0, Math.min(100, (v / props.score.max_score) * 100))}%`
const passing = computed(() => props.score.score >= props.score.pass_score)
</script>

<template>
  <UCard>
    <div class="flex items-baseline justify-between gap-2">
      <h2 class="font-semibold">{{ compact ? 'Puntaje estimado' : 'Puntaje proyectado' }}</h2>
      <UBadge :color="score.evidence === 'limitada' ? 'warning' : 'neutral'" variant="subtle">
        Evidencia {{ score.evidence }}
      </UBadge>
    </div>
    <p class="mt-2">
      <span class="text-4xl font-bold" :class="passing ? 'text-success' : ''">{{ score.score }}</span>
      <span class="text-muted"> / {{ score.max_score }}</span>
      <span class="block text-sm text-muted">Rango probable: {{ score.low }} a {{ score.high }} · clasificas con {{ score.pass_score }}</span>
    </p>
    <!-- Barra con rango y línea de clasificación -->
    <div class="relative h-4 mt-4 rounded bg-elevated" role="img"
      :aria-label="`Puntaje ${score.score} de ${score.max_score}; rango ${score.low} a ${score.high}; mínimo para clasificar ${score.pass_score}`">
      <div class="absolute inset-y-0 rounded bg-primary/25" :style="{ left: pct(score.low), width: `calc(${pct(score.high)} - ${pct(score.low)})` }" />
      <div class="absolute inset-y-0 w-1 rounded bg-primary" :style="{ left: pct(score.score) }" />
      <div class="absolute -inset-y-1 w-0.5 bg-error" :style="{ left: pct(score.pass_score) }" />
    </div>
    <div class="relative h-5 text-xs text-error">
      <span class="absolute -translate-x-1/2" :style="{ left: pct(score.pass_score) }">{{ score.pass_score }}</span>
    </div>
    <ul v-if="!compact" class="mt-3 space-y-1 text-sm">
      <li v-for="s in score.sections" :key="s.slug" class="flex justify-between gap-2">
        <span>{{ s.name }}</span>
        <span class="tabular-nums">{{ s.points }} / {{ s.max_points }}</span>
      </li>
    </ul>
    <p v-if="score.evidence === 'limitada'" class="mt-3 text-sm text-muted">
      Con pocas respuestas el número es orientativo. Haz el diagnóstico y practica para afinarlo.
    </p>
  </UCard>
</template>
