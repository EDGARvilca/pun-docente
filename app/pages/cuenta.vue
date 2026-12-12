<script setup lang="ts">
definePageMeta({ middleware: ['access'], layout: 'app' })
const supabase = useSupabaseClient()
const user = useSupabaseUser()
const toast = useToast()
const { reset } = useAccess()

const { data: profile, refresh } = await useAsyncData('profile', async () => {
  const { data } = await supabase.from('profiles').select('display_name, region, ugel, marketing_consent, terms_accepted_at').eq('id', user.value!.sub).single()
  return data as { display_name: string | null, region: string | null, ugel: string | null, marketing_consent: boolean, terms_accepted_at: string | null } | null
})

const name = ref(profile.value?.display_name ?? '')
async function saveName() {
  const v = name.value.trim().slice(0, 80)
  const { error } = await supabase.from('profiles').update({ display_name: v || null } as never).eq('id', user.value!.sub)
  toast.add(error ? { title: friendlyError(error), color: 'error' } : { title: 'Guardado', color: 'success' })
}

async function setMarketing(v: boolean) {
  const { error } = await supabase.from('profiles').update({ marketing_consent: v } as never).eq('id', user.value!.sub)
  if (error) toast.add({ title: friendlyError(error), color: 'error' })
  await refresh()
}

async function exportData() {
  const { data, error } = await supabase.rpc('export_my_data')
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); return }
  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob)
  a.download = `mis-datos-pun-docente-${new Date().toISOString().slice(0, 10)}.json`
  a.click()
  URL.revokeObjectURL(a.href)
}

const confirmText = ref('')
const deleting = ref(false)
async function deleteAccount() {
  deleting.value = true
  try {
    await $fetch('/api/account/delete', { method: 'POST', body: { confirm: confirmText.value } })
    await supabase.auth.signOut()
    reset()
    await navigateTo('/')
  } catch (e) {
    toast.add({ title: friendlyError(e), color: 'error' })
  } finally { deleting.value = false }
}
</script>

<template>
  <div class="space-y-6">
    <h1 class="text-2xl font-bold">Mi cuenta</h1>
    <UCard>
      <h2 class="font-semibold mb-3">Datos</h2>
      <p class="text-sm text-muted mb-3">Correo: {{ user?.email }}</p>
      <form class="flex gap-2" @submit.prevent="saveName">
        <UInput v-model="name" maxlength="80" placeholder="Tu nombre" class="flex-1" aria-label="Nombre" />
        <UButton type="submit">Guardar</UButton>
      </form>
      <UButton to="/onboarding" variant="link" class="mt-2 px-0">Cambiar especialidad o fecha de examen</UButton>
    </UCard>

    <UCard>
      <h2 class="font-semibold mb-3">Privacidad</h2>
      <USwitch :model-value="profile?.marketing_consent ?? false" label="Quiero recibir novedades y promociones por correo" @update:model-value="setMarketing" />
      <p class="text-sm text-muted mt-3">Puedes descargar todos tus datos o eliminar tu cuenta cuando quieras (derechos ARCO, Ley N.° 29733).</p>
      <UButton class="mt-3" variant="outline" icon="i-lucide-download" @click="exportData">Descargar mis datos</UButton>
    </UCard>

    <UCard class="ring-1 ring-error/40">
      <h2 class="font-semibold text-error mb-2">Eliminar cuenta</h2>
      <p class="text-sm">Se borran tu perfil, tu progreso, tus respuestas y tus conversaciones con el tutor. No se puede deshacer.</p>
      <form class="flex gap-2 mt-3" @submit.prevent="deleteAccount">
        <UInput v-model="confirmText" placeholder="Escribe ELIMINAR" class="flex-1" aria-label="Escribe ELIMINAR para confirmar" />
        <UButton type="submit" color="error" :disabled="confirmText !== 'ELIMINAR'" :loading="deleting">Eliminar</UButton>
      </form>
    </UCard>
  </div>
</template>
