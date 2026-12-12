<script setup lang="ts">
import type { Mood } from './Mascota.vue'
// Yachi con un globo de diálogo. El contenido va en el slot.
withDefaults(defineProps<{ mood?: Mood, size?: number, side?: 'left' | 'right' }>(), { mood: 'feliz', size: 64, side: 'left' })
</script>

<template>
  <div class="flex items-end gap-3" :class="side === 'right' ? 'flex-row-reverse' : ''">
    <Mascota :mood="mood" :size="size" class="text-primary" />
    <div class="relative flex-1 rounded-2xl border border-default bg-elevated px-4 py-3 text-sm leading-relaxed burbuja"
      :class="side === 'right' ? 'rounded-br-sm' : 'rounded-bl-sm'" aria-live="polite">
      <slot />
    </div>
  </div>
</template>

<style scoped>
@media (prefers-reduced-motion: no-preference) {
  .burbuja { animation: aparece .35s ease-out; }
}
@keyframes aparece { from { opacity: 0; transform: translateY(6px) scale(.98) } to { opacity: 1; transform: none } }
</style>
