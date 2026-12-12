<script setup lang="ts">
import { z } from 'zod'

definePageMeta({ middleware: ['access', 'staff'], layout: 'app' })
const route = useRoute()
const supabase = useSupabaseClient()
const toast = useToast()
const config = useRuntimeConfig()
const { state } = useAccess()
const isNew = computed(() => route.params.id === 'nueva')

const { data: catalog } = await useAsyncData('admin-catalog', async () => {
  const { data: program } = await supabase.from('programs').select('id').eq('slug', config.public.programSlug).single()
  const pid = (program as { id: string } | null)?.id
  const [sections, specialties, topics, sources] = await Promise.all([
    supabase.from('program_sections').select('id, name').eq('program_id', pid!).order('ord'),
    supabase.from('specialties').select('id, name').eq('program_id', pid!).order('name'),
    supabase.from('topics').select('id, name, section_id, specialty_id').eq('program_id', pid!).order('ord'),
    supabase.from('sources').select('id, title').order('title'),
  ])
  return {
    programId: pid!,
    sections: (sections.data ?? []) as { id: string, name: string }[],
    specialties: (specialties.data ?? []) as { id: string, name: string }[],
    topics: (topics.data ?? []) as { id: string, name: string, section_id: string, specialty_id: string | null }[],
    sources: (sources.data ?? []) as { id: string, title: string }[],
  }
})

interface Opt { label: string, body: string, is_correct: boolean, explanation: string }
const form = reactive({
  id: '', section_id: '', specialty_id: '', topic_id: '', source_id: '', source_ref: '',
  context: '', stem: '', difficulty: 2, status: 'draft', created_by: '',
  options: [
    { label: 'A', body: '', is_correct: true, explanation: '' },
    { label: 'B', body: '', is_correct: false, explanation: '' },
    { label: 'C', body: '', is_correct: false, explanation: '' },
  ] as Opt[],
})

if (!isNew.value) {
  const { data, error } = await supabase.from('items').select('*, item_options(label, body, is_correct, explanation)').eq('id', String(route.params.id)).single()
  if (error || !data) throw createError({ statusCode: 404, statusMessage: 'Pregunta no encontrada' })
  const d = data as Record<string, unknown> & { item_options: Opt[] }
  Object.assign(form, {
    id: d.id, section_id: d.section_id ?? '', specialty_id: d.specialty_id ?? '', topic_id: d.topic_id ?? '',
    source_id: d.source_id ?? '', source_ref: d.source_ref ?? '', context: d.context ?? '', stem: d.stem,
    difficulty: d.difficulty, status: d.status, created_by: d.created_by ?? '',
    options: d.item_options.sort((a, b) => a.label.localeCompare(b.label)).map(o => ({ ...o, explanation: o.explanation ?? '' })),
  })
}

const correct = computed({
  get: () => form.options.find(o => o.is_correct)?.label,
  set: (l) => form.options.forEach(o => { o.is_correct = o.label === l }),
})
const topicsForForm = computed(() => (catalog.value?.topics ?? []).filter(t => t.section_id === form.section_id && (!t.specialty_id || t.specialty_id === form.specialty_id)))

const schema = z.object({
  section_id: z.string().uuid('Elige la subprueba'),
  stem: z.string().trim().min(5, 'Escribe el enunciado').max(2000),
  context: z.string().max(6000),
  source_ref: z.string().max(500),
  options: z.array(z.object({ label: z.string(), body: z.string().trim().min(1, 'Completa todas las alternativas').max(1500), explanation: z.string().max(3000) })).min(3).max(4),
})

const saving = ref(false)
async function save() {
  const parsed = schema.safeParse(form)
  if (!parsed.success) { toast.add({ title: parsed.error.issues[0]?.message ?? 'Revisa el formulario', color: 'error' }); return null }
  saving.value = true
  const { data, error } = await supabase.rpc('save_item', { p: { ...form, program_id: catalog.value?.programId } } as never)
  saving.value = false
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); return null }
  toast.add({ title: 'Guardada', color: 'success' })
  if (isNew.value) await navigateTo(`/admin/pregunta/${data}`, { replace: true })
  return data as unknown as string
}

async function setStatus(s: 'in_review' | 'published' | 'retired' | 'draft') {
  const id = await save()
  if (!id) return
  const { error } = await supabase.rpc('set_item_status', { p_item_id: id, p_status: s } as never)
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); return }
  form.status = s
  toast.add({ title: 'Estado actualizado', color: 'success' })
}

function addOption() { if (form.options.length < 4) form.options.push({ label: 'D', body: '', is_correct: false, explanation: '' }) }
</script>

<template>
  <form class="space-y-4" @submit.prevent="save">
    <div class="flex items-center gap-2">
      <UButton to="/admin" variant="ghost" icon="i-lucide-arrow-left" aria-label="Volver" />
      <h1 class="text-xl font-bold flex-1">{{ isNew ? 'Nueva pregunta' : 'Editar pregunta' }}</h1>
      <UBadge variant="subtle">{{ form.status }}</UBadge>
    </div>
    <UAlert v-if="form.status === 'published'" color="warning" variant="subtle" description="Si la editas, vuelve a revisión y deja de mostrarse hasta que alguien la apruebe." />

    <div class="grid gap-3 sm:grid-cols-2">
      <UFormField label="Subprueba" required>
        <USelect v-model="form.section_id" :items="(catalog?.sections ?? []).map(s => ({ label: s.name, value: s.id }))" class="w-full" />
      </UFormField>
      <UFormField label="Especialidad" help="Vacío = común a todas">
        <USelect v-model="form.specialty_id" :items="[{ label: 'Común', value: '' }, ...(catalog?.specialties ?? []).map(s => ({ label: s.name, value: s.id }))]" class="w-full" />
      </UFormField>
      <UFormField label="Tema">
        <USelect v-model="form.topic_id" :items="topicsForForm.map(t => ({ label: t.name, value: t.id }))" class="w-full" />
      </UFormField>
      <UFormField label="Dificultad">
        <USelect v-model="form.difficulty" :items="[{ label: 'Básica', value: 1 }, { label: 'Media', value: 2 }, { label: 'Alta', value: 3 }]" class="w-full" />
      </UFormField>
      <UFormField label="Fuente oficial">
        <USelect v-model="form.source_id" :items="[{ label: 'Sin fuente', value: '' }, ...(catalog?.sources ?? []).map(s => ({ label: s.title, value: s.id }))]" class="w-full" />
      </UFormField>
      <UFormField label="Cita (página, artículo)">
        <UInput v-model="form.source_ref" maxlength="500" class="w-full" />
      </UFormField>
    </div>

    <UFormField label="Caso o texto base (opcional)">
      <UTextarea v-model="form.context" :rows="5" maxlength="6000" class="w-full" />
    </UFormField>
    <UFormField label="Enunciado" required>
      <UTextarea v-model="form.stem" :rows="2" maxlength="2000" class="w-full" />
    </UFormField>

    <fieldset class="space-y-3">
      <legend class="font-semibold mb-1">Alternativas (marca la correcta)</legend>
      <div v-for="o in form.options" :key="o.label" class="rounded-md border border-default p-3 space-y-2">
        <label class="flex items-center gap-2 font-semibold">
          <input v-model="correct" type="radio" name="correct" :value="o.label"> {{ o.label }}) {{ o.is_correct ? '· correcta' : '' }}
        </label>
        <UTextarea v-model="o.body" :rows="2" maxlength="1500" placeholder="Texto de la alternativa" class="w-full" :aria-label="`Alternativa ${o.label}`" />
        <UTextarea v-model="o.explanation" :rows="2" maxlength="3000" placeholder="Por qué es correcta o por qué falla (error típico)" class="w-full" :aria-label="`Explicación ${o.label}`" />
      </div>
      <UButton v-if="form.options.length < 4" variant="ghost" icon="i-lucide-plus" @click="addOption">Agregar alternativa D</UButton>
    </fieldset>

    <div class="flex flex-wrap gap-2">
      <UButton type="submit" :loading="saving">Guardar borrador</UButton>
      <UButton v-if="form.status === 'draft'" variant="soft" @click="setStatus('in_review')">Enviar a revisión</UButton>
      <UButton v-if="form.status === 'in_review' && (state?.isAdmin || form.created_by !== useSupabaseUser().value?.sub)" color="success" @click="setStatus('published')">Aprobar y publicar</UButton>
      <UButton v-if="state?.isAdmin && form.status === 'published'" color="error" variant="soft" @click="setStatus('retired')">Retirar</UButton>
    </div>
  </form>
</template>
