// Exige invitación canjeada + términos vigentes; y matrícula salvo en /onboarding.
export default defineNuxtRouteMiddleware(async (to) => {
  const user = useSupabaseUser()
  if (!user.value) return navigateTo('/login')
  const access = await useAccess().load()
  if (!access) return navigateTo('/login')
  if (!access.hasAccess || !access.termsOk) {
    if (to.path !== '/bienvenida') return navigateTo('/bienvenida')
    return
  }
  if (!access.enrolled && !access.isStaff && to.path !== '/onboarding' && !to.path.startsWith('/cuenta')) {
    return navigateTo('/onboarding')
  }
})
