<script setup lang="ts">
const user = useSupabaseUser()
</script>

<template>
  <section class="space-y-6 py-6">
    <Mascota mood="celebrando" :size="96" class="text-primary" />
    <h1 class="text-3xl font-bold leading-tight">Prepárate para la Prueba Nacional resolviendo casos de aula</h1>
    <p class="text-lg text-muted">
      Practica con preguntas tipo PUN, recibe la explicación de cada alternativa y mira tu puntaje proyectado
      sobre 200, con la línea de 140 siempre a la vista.
    </p>
    <ul class="space-y-2">
      <li class="flex gap-2"><UIcon name="i-lucide-check" class="text-primary mt-1" /> Diagnóstico inicial de 20 preguntas</li>
      <li class="flex gap-2"><UIcon name="i-lucide-check" class="text-primary mt-1" /> Práctica con retroalimentación y repaso espaciado</li>
      <li class="flex gap-2"><UIcon name="i-lucide-check" class="text-primary mt-1" /> Simulacros cronometrados por bloques</li>
      <li class="flex gap-2"><UIcon name="i-lucide-check" class="text-primary mt-1" /> Tutor que explica citando la fuente oficial</li>
    </ul>
    <UAlert color="info" variant="subtle" icon="i-lucide-ticket"
      title="Beta por invitación" description="Por ahora el acceso es solo para docentes con código de invitación." />
    <UButton :to="user ? '/app' : '/login'" size="xl" block>{{ user ? 'Ir a mi plan' : 'Ingresar' }}</UButton>
  </section>
</template>
