<script setup lang="ts">
definePageMeta({ middleware: ['access', 'staff'], layout: 'app' })
const supabase = useSupabaseClient()
const toast = useToast()
const { state } = useAccess()

const status = ref<'all' | 'draft' | 'in_review' | 'published' | 'retired'>('in_review')
const STATUS_LABEL = { draft: 'Borrador', in_review: 'En revisión', published: 'Publicada', retired: 'Retirada' } as const

const { data: items, refresh } = await useAsyncData('admin-items', async () => {
  let q = supabase.from('items').select('id, stem, status, updated_at, program_sections(name), specialties(name)').order('updated_at', { ascending: false }).limit(200)
  if (status.value !== 'all') q = q.eq('status', status.value)
  const { data, error } = await q
  if (error) throw createError({ statusMessage: friendlyError(error) })
  return data as unknown as { id: string, stem: string, status: keyof typeof STATUS_LABEL, updated_at: string, program_sections: { name: string } | null, specialties: { name: string } | null }[]
}, { watch: [status] })

// Invitaciones (solo admin)
const invNote = ref('')
const invUses = ref(1)
const newCode = ref<string | null>(null)
const { data: invitations, refresh: refreshInv } = await useAsyncData('admin-invitations', async () => {
  if (!state.value?.isAdmin) return []
  const { data } = await supabase.from('invitations').select('id, note, uses, max_uses, expires_at').order('created_at', { ascending: false }).limit(50)
  return (data ?? []) as { id: string, note: string | null, uses: number, max_uses: number, expires_at: string }[]
})
async function createInvite() {
  const { data, error } = await supabase.rpc('create_invitation', { p_note: invNote.value.slice(0, 200), p_max_uses: invUses.value, p_days: 30 } as never)
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); return }
  newCode.value = data as unknown as string
  invNote.value = ''
  await refreshInv()
}
</script>

<template>
  <div class="space-y-8">
    <section class="space-y-3">
      <div class="flex items-center justify-between gap-2">
        <h1 class="text-2xl font-bold">Banco de preguntas</h1>
        <UButton to="/admin/pregunta/nueva" icon="i-lucide-plus">Nueva</UButton>
      </div>
      <USelect v-model="status" :items="[{ label: 'Todas', value: 'all' }, ...Object.entries(STATUS_LABEL).map(([value, label]) => ({ label, value }))]" class="w-48" aria-label="Filtrar por estado" />
      <ul class="divide-y divide-default">
        <li v-for="i in items" :key="i.id">
          <NuxtLink :to="`/admin/pregunta/${i.id}`" class="block py-3 hover:bg-elevated px-2 rounded">
            <p class="line-clamp-2">{{ i.stem }}</p>
            <p class="text-xs text-muted mt-1">
              <UBadge size="sm" variant="subtle" :color="i.status === 'published' ? 'success' : i.status === 'in_review' ? 'warning' : 'neutral'">{{ STATUS_LABEL[i.status] }}</UBadge>
              {{ i.program_sections?.name }}<template v-if="i.specialties"> · {{ i.specialties.name }}</template>
            </p>
          </NuxtLink>
        </li>
        <li v-if="!items?.length" class="py-6 text-muted text-center">No hay preguntas en este estado.</li>
      </ul>
    </section>

    <section v-if="state?.isAdmin" class="space-y-3">
      <h2 class="text-xl font-bold">Invitaciones</h2>
      <form class="flex flex-wrap gap-2" @submit.prevent="createInvite">
        <UInput v-model="invNote" placeholder="Nota (p. ej. grupo UGEL 03)" maxlength="200" class="flex-1 min-w-48" aria-label="Nota" />
        <UInput v-model.number="invUses" type="number" min="1" max="1000" class="w-24" aria-label="Usos máximos" />
        <UButton type="submit">Crear código</UButton>
      </form>
      <UAlert v-if="newCode" color="success" variant="subtle" title="Código creado (cópialo ahora, no se vuelve a mostrar)">
        <template #description><code class="text-lg font-mono select-all">{{ newCode }}</code></template>
      </UAlert>
      <ul class="text-sm divide-y divide-default">
        <li v-for="inv in invitations" :key="inv.id" class="py-2 flex justify-between gap-2">
          <span>{{ inv.note || 'Sin nota' }}</span>
          <span class="text-muted tabular-nums">{{ inv.uses }}/{{ inv.max_uses }} · vence {{ new Date(inv.expires_at).toLocaleDateString('es-PE') }}</span>
        </li>
      </ul>
    </section>
  </div>
</template>
