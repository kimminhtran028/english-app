// Nạp nhận diện của trung tâm trước khi vẽ trang để không bị nháy màu.
export default defineNuxtPlugin(async () => {
  const center = useCenter()
  center.value = await $fetch<CenterInfo>('/api/center').catch(() => center.value)
  const { style } = document.documentElement
  for (const key of ['primary', 'accent', 'highlight']) {
    const color = center.value.theme[key]
    if (color) style.setProperty(`--${key}`, color)
  }
  if (center.value.background) style.setProperty('--backdrop', `url(${JSON.stringify(center.value.background)})`)
  useHead({ title: center.value.name })
})
