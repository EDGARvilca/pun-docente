<script setup lang="ts">
const user = useSupabaseUser()
const supabase = useSupabaseClient()
const { state, reset } = useAccess()

async function logout() {
  await supabase.auth.signOut()
  reset()
  await navigateTo('/')
}
</script>

<template>
  <div class="min-h-dvh flex flex-col bg-default">
    <a href="#contenido" class="sr-only focus:not-sr-only focus:absolute focus:p-2 focus:bg-primary focus:text-inverted">Saltar al contenido</a>
    <header class="border-b border-default">
      <nav class="max-w-3xl mx-auto px-4 h-14 flex items-center gap-3" aria-label="Principal">
        <NuxtLink :to="user ? '/app' : '/'" class="font-semibold text-primary">PUN Docente <UBadge size="sm" variant="subtle">beta</UBadge></NuxtLink>
        <div class="flex-1" />
        <template v-if="user">
          <UButton v-if="state?.isStaff" to="/admin" variant="ghost" size="sm" icon="i-lucide-shield">Admin</UButton>
          <UButton to="/cuenta" variant="ghost" size="sm" icon="i-lucide-user">Mi cuenta</UButton>
          <UButton variant="ghost" size="sm" color="neutral" icon="i-lucide-log-out" aria-label="Cerrar sesión" @click="logout" />
        </template>
        <UButton v-else to="/login" size="sm">Ingresar</UButton>
      </nav>
    </header>
    <main id="contenido" class="flex-1 max-w-3xl w-full mx-auto px-4 py-6">
      <slot />
    </main>
    <footer class="border-t border-default text-sm text-muted">
      <div class="max-w-3xl mx-auto px-4 py-4 flex flex-wrap gap-4">
        <NuxtLink to="/privacidad" class="underline">Privacidad</NuxtLink>
        <NuxtLink to="/terminos" class="underline">Términos</NuxtLink>
        <span>Contenido basado en documentos oficiales del MINEDU. No somos una entidad del Estado.</span>
      </div>
    </footer>
  </div>
</template>
