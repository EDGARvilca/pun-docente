<script setup lang="ts">
// Yachi: mascota original de la plataforma (una tiza con chalina).
// "Yachi" viene del quechua yachay (saber, aprender). Nombre provisional.
export type Mood = 'feliz' | 'pensando' | 'celebrando' | 'animando' | 'empatico'
const props = withDefaults(defineProps<{ mood?: Mood, size?: number, animate?: boolean }>(), {
  mood: 'feliz', size: 72, animate: true,
})
const ink = '#1f2937'
</script>

<template>
  <svg :width="size" :height="size * 140 / 120" viewBox="0 0 120 140" role="img"
    :aria-label="`Yachi, ${mood}`" class="shrink-0 overflow-visible" :class="animate ? `yachi yachi-${mood}` : ''">
    <!-- sombra -->
    <ellipse cx="60" cy="132" rx="28" ry="5" fill="currentColor" opacity=".12" />
    <!-- brazos -->
    <g :stroke="ink" stroke-width="3" stroke-linecap="round" fill="none">
      <template v-if="mood === 'celebrando'">
        <path d="M31 78 L14 52" /><path d="M89 78 L106 52" />
      </template>
      <template v-else-if="mood === 'pensando'">
        <path d="M31 84 L20 100" /><path d="M89 84 Q100 78 82 72" />
      </template>
      <template v-else-if="mood === 'animando'">
        <path d="M31 84 L20 100" /><path d="M89 80 L104 62" />
      </template>
      <template v-else>
        <path d="M31 84 L20 100" /><path d="M89 84 L100 100" />
      </template>
    </g>
    <!-- mano con pulgar arriba -->
    <circle v-if="mood === 'animando'" cx="105" cy="59" r="5" fill="#FBF7EE" :stroke="ink" stroke-width="3" />
    <!-- cuerpo de tiza -->
    <rect x="30" y="18" width="60" height="106" rx="26" fill="#FBF7EE" :stroke="ink" stroke-width="3" />
    <path d="M40 26 Q60 16 80 26" stroke="#e7dfcc" stroke-width="5" stroke-linecap="round" fill="none" />
    <circle cx="44" cy="104" r="2" fill="#e7dfcc" /><circle cx="74" cy="110" r="2.5" fill="#e7dfcc" />
    <!-- chalina -->
    <path d="M30 86 Q60 96 90 86 L90 96 Q60 106 30 96 Z" fill="#0f766e" :stroke="ink" stroke-width="2.5" stroke-linejoin="round" />
    <path d="M76 98 L84 120 L74 118 Z" fill="#0f766e" :stroke="ink" stroke-width="2.5" stroke-linejoin="round" />
    <path d="M40 92 L44 90 M52 95 L56 93 M64 95 L68 93" stroke="#f59e0b" stroke-width="2" stroke-linecap="round" />
    <!-- mejillas -->
    <circle cx="41" cy="70" r="5" fill="#fb7185" opacity=".35" />
    <circle cx="79" cy="70" r="5" fill="#fb7185" opacity=".35" />
    <!-- ojos -->
    <g :fill="ink" :stroke="ink" stroke-width="3" stroke-linecap="round">
      <template v-if="mood === 'celebrando'">
        <path d="M43 60 Q48 52 53 60" fill="none" /><path d="M67 60 Q72 52 77 60" fill="none" />
      </template>
      <template v-else-if="mood === 'animando'">
        <ellipse cx="48" cy="58" rx="4" ry="5" stroke="none" /><circle cx="49.5" cy="56" r="1.3" fill="#fff" stroke="none" />
        <path d="M67 59 Q72 55 77 59" fill="none" />
      </template>
      <template v-else-if="mood === 'pensando'">
        <ellipse cx="49" cy="55" rx="4" ry="5" stroke="none" /><ellipse cx="73" cy="55" rx="4" ry="5" stroke="none" />
        <circle cx="50.5" cy="53" r="1.3" fill="#fff" stroke="none" /><circle cx="74.5" cy="53" r="1.3" fill="#fff" stroke="none" />
        <path d="M43 45 L54 47" fill="none" /><path d="M68 47 L78 44" fill="none" />
      </template>
      <template v-else>
        <ellipse cx="48" cy="58" rx="4" ry="5" stroke="none" /><ellipse cx="72" cy="58" rx="4" ry="5" stroke="none" />
        <circle cx="49.5" cy="56" r="1.3" fill="#fff" stroke="none" /><circle cx="73.5" cy="56" r="1.3" fill="#fff" stroke="none" />
        <template v-if="mood === 'empatico'">
          <path d="M42 48 L53 45" fill="none" /><path d="M67 45 L78 48" fill="none" />
        </template>
      </template>
    </g>
    <!-- boca -->
    <g :stroke="ink" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">
      <path v-if="mood === 'celebrando'" d="M51 68 Q60 82 69 68 Z" fill="#9f1239" />
      <path v-else-if="mood === 'pensando'" d="M55 73 Q60 71 66 73" fill="none" />
      <path v-else-if="mood === 'empatico'" d="M53 74 Q60 70 67 74" fill="none" />
      <path v-else d="M52 69 Q60 77 68 69" fill="none" />
    </g>
    <!-- extras -->
    <g v-if="mood === 'celebrando'" fill="#f59e0b">
      <path d="M12 30 l3 6 6 3 -6 3 -3 6 -3 -6 -6 -3 6 -3z" />
      <path d="M104 24 l2 4 4 2 -4 2 -2 4 -2 -4 -4 -2 4 -2z" />
    </g>
    <g v-if="mood === 'pensando'" fill="#94a3b8">
      <circle cx="96" cy="34" r="3" /><circle cx="104" cy="24" r="4" /><circle cx="113" cy="12" r="5" />
    </g>
  </svg>
</template>

<style scoped>
@media (prefers-reduced-motion: no-preference) {
  .yachi { transform-origin: 50% 95%; animation: yachi-bob 3.2s ease-in-out infinite; }
  .yachi-celebrando { animation: yachi-jump .9s ease-in-out 2, yachi-bob 3.2s ease-in-out 1.8s infinite; }
}
@keyframes yachi-bob { 0%, 100% { transform: translateY(0) } 50% { transform: translateY(-3px) } }
@keyframes yachi-jump { 0%, 100% { transform: translateY(0) } 40% { transform: translateY(-10px) rotate(-3deg) } }
</style>
