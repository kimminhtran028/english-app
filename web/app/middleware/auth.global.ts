export default defineNuxtRouteMiddleware(async (to) => {
  const me = useMe()
  if (me.value === undefined) me.value = await $fetch<Me | null>('/api/auth/me').catch(() => null)
  if (!me.value && to.path !== '/login') return navigateTo('/login')
  if (me.value && to.path === '/login') return navigateTo('/books')
})
