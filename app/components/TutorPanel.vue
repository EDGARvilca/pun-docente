<script setup lang="ts">
// Yachi explica una pregunta ya respondida.
const props = defineProps<{ itemId: string, wrong?: boolean }>()
const { messages, loading, remaining, ask, reset } = useYachiChat('/api/tutor', () => ({ itemId: props.itemId }))
const input = ref('')
const open = ref(false)

const quick = computed(() => [
  ...(props.wrong ? ['¿Por qué mi respuesta no es correcta?'] : ['¿Por qué esta es la correcta?']),
  'Explícamelo más simple',
  'Dame una regla para recordarlo',
  'Dame otro ejemplo de aula',
])
watch(() => props.itemId, () => { reset(); open.value = false })
function send(text: string) { open.value = true; input.value = ''; ask(text) }
defineExpose({ send })
</script>

<template>
  <div class="space-y-3">
    <div class="flex flex-wrap gap-2">
      <UButton v-for="q in quick" :key="q" size="sm" variant="soft" icon="i-lucide-sparkles" :disabled="loading" @click="send(q)">{{ q }}</UButton>
    </div>
    <div v-if="open" class="space-y-3 rounded-xl border border-default p-3">
      <div aria-live="polite" class="space-y-3">
        <template v-for="(m, i) in messages" :key="i">
          <p v-if="m.role === 'user'" class="ml-10 whitespace-pre-line rounded-2xl rounded-br-sm bg-primary/10 px-4 py-2 text-sm">{{ m.content }}</p>
          <MascotaDice v-else :mood="m.content ? 'feliz' : 'pensando'" :size="40">
            <YachiTexto v-if="m.content" :text="m.content" /><p v-else class="animate-pulse">Déjame pensar…</p>
          </MascotaDice>
        </template>
      </div>
      <form class="flex gap-2" @submit.prevent="send(input)">
        <UInput v-model="input" maxlength="1000" placeholder="Pregúntale algo más a Yachi" class="flex-1" aria-label="Tu pregunta a Yachi" />
        <UButton type="submit" :loading="loading" icon="i-lucide-send" aria-label="Enviar" />
      </form>
      <p class="text-xs text-muted">
        Yachi puede equivocarse; contrasta con la fuente citada.
        <template v-if="remaining !== null"> Te quedan {{ remaining }} consultas hoy.</template>
      </p>
    </div>
  </div>
</template>
