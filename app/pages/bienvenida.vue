<script setup lang="ts">
definePageMeta({ middleware: [] })
const supabase = useSupabaseClient()
const config = useRuntimeConfig()
const { load } = useAccess()
const toast = useToast()

const access = await load(true)
const code = ref('')
const accepted = ref(false)
const loading = ref(false)

async function submit() {
  if (!accepted.value) { toast.add({ title: 'Debes aceptar los términos y la política de privacidad.', color: 'warning' }); return }
  loading.value = true
  const terms = config.public.termsVersion
  const { error } = access?.hasAccess
    ? await supabase.rpc('accept_terms', { p_terms_version: terms } as never)
    : await supabase.rpc('redeem_invite', { p_code: code.value.trim(), p_terms_version: terms } as never)
  loading.value = false
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); return }
  const a = await load(true)
  await navigateTo(a?.enrolled ? '/app' : '/onboarding')
}
</script>

<template>
  <section class="max-w-md mx-auto space-y-5 py-4">
    <h1 class="text-2xl font-bold">{{ access?.hasAccess ? 'Actualizamos los términos' : 'Bienvenida, bienvenido' }}</h1>
    <p v-if="!access?.hasAccess" class="text-muted">La beta es por invitación. Escribe el código que te compartimos.</p>
    <form class="space-y-4" @submit.prevent="submit">
      <UFormField v-if="!access?.hasAccess" label="Código de invitación" name="code">
        <UInput v-model="code" autocomplete="off" autocapitalize="characters" maxlength="64" required class="w-full" size="lg" />
      </UFormField>
      <UCheckbox v-model="accepted">
        <template #label>
          Acepto los <NuxtLink to="/terminos" target="_blank" class="underline">términos de uso</NuxtLink> y autorizo
          el tratamiento de mis datos personales según la <NuxtLink to="/privacidad" target="_blank" class="underline">política de privacidad</NuxtLink> (Ley N.° 29733).
        </template>
      </UCheckbox>
      <UButton type="submit" block size="lg" :loading="loading">Continuar</UButton>
    </form>
  </section>
</template>
