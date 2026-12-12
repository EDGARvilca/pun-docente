<script setup lang="ts">
const user = useSupabaseUser()
const redirect = useSupabaseCookieRedirect()
watch(user, () => {
  if (user.value) {
    const path = redirect.pluck()
    // Solo rutas internas (evita redirecciones abiertas)
    navigateTo(path && path.startsWith('/') && !path.startsWith('//') ? path : '/app')
  }
}, { immediate: true })
</script>

<template>
  <div class="py-12 text-center text-muted" role="status">Ingresando…</div>
</template>
