<script setup lang="ts">
import type { SessionItem } from '#shared/types'

const props = defineProps<{ item: SessionItem, reveal: boolean, disabled?: boolean, index: number, total: number }>()
const emit = defineEmits<{ answer: [optionId: string] }>()
const selected = ref<string | undefined>(props.item.answer?.option_id)
watch(() => props.item.id, () => { selected.value = props.item.answer?.option_id })

const fb = computed(() => props.reveal ? props.item.answer?.feedback : undefined)
function optionFb(id: string) { return fb.value?.options.find(o => o.id === id) }
const answered = computed(() => !!props.item.answer)
</script>

<template>
  <article class="space-y-4" :aria-label="`Pregunta ${index + 1} de ${total}`">
    <p class="text-sm text-muted">{{ item.section.name }}<template v-if="item.topic"> · {{ item.topic }}</template></p>
    <!-- Texto plano: nunca v-html (evita XSS desde el banco) -->
    <div v-if="item.context" class="prose-case whitespace-pre-line rounded-md bg-elevated p-4">{{ item.context }}</div>
    <h2 class="prose-case font-semibold whitespace-pre-line">{{ index + 1 }}. {{ item.stem }}</h2>

    <fieldset :disabled="disabled || answered" class="space-y-2">
      <legend class="sr-only">Alternativas</legend>
      <label v-for="o in item.options" :key="o.id"
        class="flex gap-3 rounded-md border p-3 cursor-pointer has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-primary"
        :class="[
          fb && optionFb(o.id)?.is_correct ? 'border-success bg-success/10' :
          fb && selected === o.id ? 'border-error bg-error/10' :
          selected === o.id ? 'border-primary bg-primary/10' : 'border-default',
        ]">
        <input v-model="selected" type="radio" :name="`q-${item.id}`" :value="o.id" class="mt-1.5 accent-(--ui-primary)">
        <span class="flex-1">
          <span class="font-semibold">{{ o.label }})</span> {{ o.body }}
          <span v-if="fb && optionFb(o.id)?.is_correct" class="sr-only"> (respuesta correcta)</span>
          <span v-if="fb && optionFb(o.id)?.explanation" class="block mt-1 text-sm text-muted">{{ optionFb(o.id)?.explanation }}</span>
        </span>
      </label>
    </fieldset>

    <UButton v-if="!answered" size="lg" block :disabled="!selected || disabled" @click="selected && emit('answer', selected)">
      Responder
    </UButton>

    <div v-if="fb" role="status" class="space-y-2">
      <UAlert :color="item.answer?.is_correct ? 'success' : 'error'" variant="subtle"
        :icon="item.answer?.is_correct ? 'i-lucide-check-circle' : 'i-lucide-x-circle'"
        :title="item.answer?.is_correct ? '¡Correcto!' : 'No es la respuesta correcta'" />
      <p v-if="fb.source" class="text-sm text-muted">
        Fuente:
        <a v-if="fb.source.url" :href="fb.source.url" target="_blank" rel="noopener noreferrer" class="underline">{{ fb.source.title }}</a>
        <span v-else>{{ fb.source.title }}</span>
        <template v-if="fb.source.ref"> ({{ fb.source.ref }})</template>
      </p>
    </div>
    <p v-else-if="answered" class="text-sm text-muted" role="status">Respuesta guardada. Verás la corrección al terminar.</p>
  </article>
</template>
