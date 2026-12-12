<script setup lang="ts">
import { z } from 'zod'

definePageMeta({ middleware: ['access'] })
const supabase = useSupabaseClient()
const config = useRuntimeConfig()
const toast = useToast()
const { load } = useAccess()

const { data: specialties } = await useAsyncData('specialties', async () => {
  const { data } = await supabase.from('specialties')
    .select('id, name, programs!inner(slug)')
    .eq('is_active', true).eq('programs.slug', config.public.programSlug).order('name')
  return (data ?? []) as { id: string, name: string }[]
})

const form = reactive({ specialty: '', examDate: '2027-08-01', minutes: 45, region: '', ugel: '' })
const loading = ref(false)

const schema = z.object({
  specialty: z.string().uuid('Elige tu especialidad'),
  examDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  minutes: z.number().int().min(10).max(240),
  region: z.string().trim().max(60),
  ugel: z.string().trim().max(120),
})

async function save() {
  const parsed = schema.safeParse(form)
  if (!parsed.success) { toast.add({ title: parsed.error.issues[0]?.message ?? 'Revisa los datos', color: 'error' }); return }
  loading.value = true
  const { error } = await supabase.rpc('enroll', {
    p_program_slug: config.public.programSlug, p_specialty_id: parsed.data.specialty,
    p_exam_date: parsed.data.examDate, p_daily_minutes: parsed.data.minutes,
  } as never)
  if (!error && (parsed.data.region || parsed.data.ugel)) {
    const user = useSupabaseUser()
    await supabase.from('profiles').update({ region: parsed.data.region || null, ugel: parsed.data.ugel || null } as never).eq('id', user.value!.sub)
  }
  loading.value = false
  if (error) { toast.add({ title: friendlyError(error), color: 'error' }); return }
  await load(true)
  await navigateTo('/app')
}

const regions = ['Amazonas','Áncash','Apurímac','Arequipa','Ayacucho','Cajamarca','Callao','Cusco','Huancavelica','Huánuco','Ica','Junín','La Libertad','Lambayeque','Lima Metropolitana','Lima Provincias','Loreto','Madre de Dios','Moquegua','Pasco','Piura','Puno','San Martín','Tacna','Tumbes','Ucayali']
</script>

<template>
  <section class="max-w-md mx-auto space-y-5">
    <h1 class="text-2xl font-bold">Arma tu plan</h1>
    <form class="space-y-4" @submit.prevent="save">
      <UFormField label="Especialidad a la que postulas" name="specialty" required>
        <USelect v-model="form.specialty" :items="(specialties ?? []).map(s => ({ label: s.name, value: s.id }))"
          placeholder="Elige una" class="w-full" size="lg" />
      </UFormField>
      <UFormField label="Fecha de tu examen" name="examDate" help="La Prueba Nacional está programada para el 1 de agosto de 2027.">
        <UInput v-model="form.examDate" type="date" class="w-full" size="lg" />
      </UFormField>
      <UFormField label="Minutos de estudio al día" name="minutes">
        <USelect v-model="form.minutes" :items="[20, 30, 45, 60, 90].map(m => ({ label: `${m} minutos`, value: m }))" class="w-full" size="lg" />
      </UFormField>
      <UFormField label="Región (opcional)" name="region">
        <USelect v-model="form.region" :items="regions" placeholder="Elige tu región" class="w-full" size="lg" />
      </UFormField>
      <UFormField label="UGEL (opcional)" name="ugel">
        <UInput v-model="form.ugel" maxlength="120" class="w-full" size="lg" />
      </UFormField>
      <UButton type="submit" block size="lg" :loading="loading">Guardar y empezar</UButton>
    </form>
  </section>
</template>
