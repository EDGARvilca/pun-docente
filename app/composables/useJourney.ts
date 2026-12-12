import type { Journey } from '#shared/types'

// Estado compartido del camino de estudio (barra superior, plan y temario)
export function useJourney() {
  const supabase = useSupabaseClient()
  const journey = useState<Journey | null>('journey', () => null)
  async function refresh() {
    const { data, error } = await supabase.rpc('my_journey')
    if (error) throw createError({ statusMessage: friendlyError(error) })
    journey.value = data as unknown as Journey
    return journey.value
  }
  return { journey, refresh }
}
