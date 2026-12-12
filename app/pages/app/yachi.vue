<script setup lang="ts">
definePageMeta({ middleware: ['access'], layout: 'app' })
const { journey, refresh } = useJourney()
if (!journey.value) await refresh().catch(() => null)
const { messages, loading, remaining, ask, reset } = useYachiChat('/api/chat', () => ({}), 11)
const input = ref('')
const list = ref<HTMLElement | null>(null)

const weakest = computed(() => [...(journey.value?.topics ?? [])].filter(t => t.items)
  .sort((a, b) => b.exam_pct * (1 - b.mastery) - a.exam_pct * (1 - a.mastery))[0]?.name)
const starters = computed(() => [
  { icon: 'i-lucide-clock', text: 'Tengo 10 minutos, ¿qué estudio?' },
  { icon: 'i-lucide-book-open', text: `Enséñame ${weakest.value ?? 'indagación científica'}` },
  { icon: 'i-lucide-circle-help', text: 'Ponme a prueba con un caso' },
  { icon: 'i-lucide-baby', text: 'Explícame el enfoque por competencias como si tuviera cinco años' },
])
const followUps = ['Ponme a prueba sobre esto', 'Explícamelo más simple', 'Dame una regla para recordarlo']

async function send(text: string) {
  input.value = ''
  await ask(text)
}
watch(() => messages.value.map(m => m.content.length).join(), async () => {
  await nextTick()
  list.value?.lastElementChild?.scrollIntoView({ block: 'end', behavior: 'smooth' })
})
</script>

<template>
  <div class="flex flex-col gap-4 min-h-[calc(100dvh-10rem)]">
    <header class="flex items-center justify-between gap-2">
      <h1 class="text-2xl font-bold">Habla con Yachi</h1>
      <UButton v-if="messages.length" variant="ghost" size="sm" icon="i-lucide-plus" @click="reset">Nuevo chat</UButton>
    </header>

    <div v-if="!messages.length" class="flex-1 grid place-content-center gap-6 text-center">
      <Mascota mood="feliz" :size="110" class="mx-auto text-primary" />
      <div>
        <p class="text-lg font-semibold">¡Hola! Soy Yachi.</p>
        <p class="text-muted">Pregúntame lo que quieras sobre la Prueba Nacional, la didáctica de CyT o el currículo.</p>
      </div>
      <div class="grid gap-2 sm:grid-cols-2 max-w-xl mx-auto text-left">
        <UButton v-for="s in starters" :key="s.text" variant="outline" color="neutral" :icon="s.icon" class="justify-start" @click="send(s.text)">{{ s.text }}</UButton>
      </div>
    </div>

    <div v-else ref="list" class="flex-1 space-y-4" aria-live="polite">
      <template v-for="(m, i) in messages" :key="i">
        <p v-if="m.role === 'user'" class="ml-auto max-w-[85%] w-fit whitespace-pre-line rounded-2xl rounded-br-sm bg-primary text-inverted px-4 py-2">{{ m.content }}</p>
        <div v-else class="space-y-2">
          <MascotaDice :mood="m.content ? 'feliz' : 'pensando'" :size="44">
            <YachiTexto v-if="m.content" :text="m.content" /><p v-else class="animate-pulse">Déjame pensar…</p>
          </MascotaDice>
          <div v-if="i === messages.length - 1 && m.content && !loading" class="flex flex-wrap gap-2 pl-14">
            <UButton v-for="f in followUps" :key="f" size="xs" variant="soft" @click="send(f)">{{ f }}</UButton>
          </div>
        </div>
      </template>
    </div>

    <form class="sticky bottom-16 lg:bottom-4 flex gap-2 rounded-2xl border border-default bg-default p-2 shadow-sm" @submit.prevent="send(input)">
      <UInput v-model="input" maxlength="1000" placeholder="Escríbele a Yachi" class="flex-1" variant="none" aria-label="Mensaje para Yachi" />
      <UButton type="submit" :loading="loading" icon="i-lucide-send" aria-label="Enviar" />
    </form>
    <p class="text-xs text-muted text-center -mt-2">
      Yachi es una IA y puede equivocarse.<template v-if="remaining !== null"> Te quedan {{ remaining }} mensajes hoy.</template>
    </p>
  </div>
</template>
