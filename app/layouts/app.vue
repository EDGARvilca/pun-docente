<script setup lang="ts">
// Estructura principal de la app: barra lateral (PC), barra inferior (celular)
// y barra superior con racha, minutos de hoy y días para el examen.
const supabase = useSupabaseClient()
const route = useRoute()
const { state, reset } = useAccess()
const { journey, refresh } = useJourney()
if (!journey.value) await refresh().catch(() => null)
watch(() => route.fullPath, () => { refresh().catch(() => null) })

const nav = computed(() => [
  { to: '/app', label: 'Mi plan', icon: 'i-lucide-map', exact: true },
  { to: '/app/temario', label: 'Temario', icon: 'i-lucide-list-tree' },
  { to: '/app/yachi', label: 'Yachi', icon: 'i-lucide-message-circle' },
  { to: '/cuenta', label: 'Mi cuenta', icon: 'i-lucide-user' },
  ...(state.value?.isStaff ? [{ to: '/admin', label: 'Admin', icon: 'i-lucide-shield' }] : []),
])
const isActive = (item: { to: string, exact?: boolean }) =>
  item.exact ? route.path === item.to : route.path.startsWith(item.to)

const goalPct = computed(() => {
  const j = journey.value
  return j ? Math.min(100, Math.round((j.minutes_today / Math.max(1, j.daily_minutes)) * 100)) : 0
})

async function logout() {
  await supabase.auth.signOut()
  reset()
  journey.value = null
  await navigateTo('/')
}
</script>

<template>
  <div class="min-h-dvh bg-default lg:grid lg:grid-cols-[15rem_1fr]">
    <a href="#contenido" class="sr-only focus:not-sr-only focus:absolute focus:z-50 focus:p-2 focus:bg-primary focus:text-inverted">Saltar al contenido</a>

    <!-- Barra lateral -->
    <aside class="hidden lg:flex flex-col border-r border-default bg-elevated/40 p-4 gap-1 sticky top-0 h-dvh">
      <NuxtLink to="/app" class="flex items-center gap-2 px-2 mb-4">
        <Mascota :size="34" :animate="false" />
        <span class="font-bold text-lg leading-tight">PUN Docente<br><span class="text-xs font-normal text-muted">Secundaria · CyT · beta</span></span>
      </NuxtLink>
      <NuxtLink v-for="item in nav" :key="item.to" :to="item.to"
        class="flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium transition-colors"
        :class="isActive(item) ? 'bg-primary/10 text-primary' : 'text-muted hover:bg-elevated hover:text-default'"
        :aria-current="isActive(item) ? 'page' : undefined">
        <UIcon :name="item.icon" class="size-5" />{{ item.label }}
      </NuxtLink>
      <div class="flex-1" />
      <UButton variant="ghost" color="neutral" icon="i-lucide-log-out" size="sm" @click="logout">Cerrar sesión</UButton>
      <p class="px-2 text-xs text-muted">
        <NuxtLink to="/privacidad" class="underline">Privacidad</NuxtLink> ·
        <NuxtLink to="/terminos" class="underline">Términos</NuxtLink>
      </p>
    </aside>

    <div class="flex flex-col min-w-0 pb-16 lg:pb-0">
      <!-- Barra superior -->
      <header class="sticky top-0 z-20 border-b border-default bg-default/90 backdrop-blur">
        <div class="max-w-4xl mx-auto px-4 h-14 flex items-center gap-3">
          <NuxtLink to="/app" class="lg:hidden flex items-center gap-2 font-bold">
            <Mascota :size="26" :animate="false" />PUN Docente
          </NuxtLink>
          <div class="flex-1" />
          <template v-if="journey">
            <UTooltip :text="`${journey.streak} ${journey.streak === 1 ? 'día seguido' : 'días seguidos'} estudiando`">
              <span class="flex items-center gap-1 font-semibold tabular-nums" :class="journey.streak ? 'text-amber-600' : 'text-muted'">
                <UIcon name="i-lucide-flame" class="size-5" />{{ journey.streak }}
                <span class="sr-only">días de racha</span>
              </span>
            </UTooltip>
            <UTooltip :text="`Hoy: ${journey.minutes_today} de ${journey.daily_minutes} minutos`">
              <span class="flex items-center gap-2 text-sm tabular-nums">
                <UIcon name="i-lucide-clock" class="size-4 text-muted" />
                <span class="hidden sm:inline">{{ journey.minutes_today }}/{{ journey.daily_minutes }} min</span>
                <UProgress :model-value="goalPct" size="sm" class="w-16" :aria-label="`Meta de hoy al ${goalPct}%`" />
              </span>
            </UTooltip>
          </template>
        </div>
      </header>

      <main id="contenido" class="flex-1 w-full max-w-4xl mx-auto px-4 py-6">
        <slot />
      </main>
    </div>

    <!-- Barra inferior en celular -->
    <nav class="lg:hidden fixed bottom-0 inset-x-0 z-30 border-t border-default bg-default/95 backdrop-blur" aria-label="Principal">
      <ul class="flex justify-around">
        <li v-for="item in nav.slice(0, 4)" :key="item.to">
          <NuxtLink :to="item.to" class="flex flex-col items-center gap-0.5 px-3 py-2 text-xs"
            :class="isActive(item) ? 'text-primary font-semibold' : 'text-muted'" :aria-current="isActive(item) ? 'page' : undefined">
            <UIcon :name="item.icon" class="size-5" />{{ item.label }}
          </NuxtLink>
        </li>
      </ul>
    </nav>
  </div>
</template>
