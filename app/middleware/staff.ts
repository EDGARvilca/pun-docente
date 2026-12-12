export default defineNuxtRouteMiddleware(async () => {
  const access = await useAccess().load()
  if (!access?.isStaff) return navigateTo('/app')
})
