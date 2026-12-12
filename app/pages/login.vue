<script setup lang="ts">
import { z } from 'zod'

const supabase = useSupabaseClient()
const user = useSupabaseUser()
const toast = useToast()
const email = ref('')
const sent = ref(false)
const loading = ref(false)

watchEffect(() => { if (user.value) navigateTo('/app') })

const emailSchema = z.string().trim().toLowerCase().email('Escribe un correo válido').max(254)

function redirectTo() {
  return `${window.location.origin}/confirm`
}

async function withGoogle() {
  loading.value = true
  const { error } = await supabase.auth.signInWithOAuth({ provider: 'google', options: { redirectTo: redirectTo() } })
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); loading.value = false }
}

async function withEmail() {
  const parsed = emailSchema.safeParse(email.value)
  if (!parsed.success) { toast.add({ title: parsed.error.issues[0]?.message ?? 'Correo inválido', color: 'error' }); return }
  loading.value = true
  const { error } = await supabase.auth.signInWithOtp({
    email: parsed.data,
    options: { emailRedirectTo: redirectTo(), shouldCreateUser: true },
  })
  loading.value = false
  // Mismo mensaje exista o no la cuenta (no revelamos qué correos están registrados)
  if (error && !/rate|limit/i.test(error.message)) { toast.add({ title: 'No pudimos enviar el enlace. Intenta en unos minutos.', color: 'error' }); return }
  if (error) { toast.add({ title: 'Espera un minuto antes de pedir otro enlace.', color: 'warning' }); return }
  sent.value = true
}
</script>

<template>
  <section class="max-w-sm mx-auto space-y-6 py-6">
    <h1 class="text-2xl font-bold">Ingresar</h1>
    <MascotaDice mood="feliz" :size="56">¡Hola! Soy Yachi. Ingresa con tu correo y te mando un enlace para entrar, sin contraseñas.</MascotaDice>
    <UButton block size="lg" color="neutral" variant="outline" icon="i-simple-icons-google" :loading="loading" @click="withGoogle">
      Continuar con Google
    </UButton>
    <USeparator label="o con tu correo" />
    <div v-if="sent" role="status">
      <UAlert color="success" variant="subtle" icon="i-lucide-mail-check" title="Revisa tu correo"
        description="Te enviamos un enlace para ingresar. Puede tardar un par de minutos; revisa también spam." />
    </div>
    <form v-else class="space-y-3" @submit.prevent="withEmail">
      <UFormField label="Correo electrónico" name="email">
        <UInput v-model="email" type="email" autocomplete="email" inputmode="email" required class="w-full" size="lg" />
      </UFormField>
      <UButton type="submit" block size="lg" :loading="loading">Enviarme un enlace</UButton>
    </form>
    <p class="text-sm text-muted">Al ingresar aceptas el tratamiento de tus datos según la <NuxtLink to="/privacidad" class="underline">política de privacidad</NuxtLink>.</p>
  </section>
</template>
