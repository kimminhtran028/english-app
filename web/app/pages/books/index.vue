<script setup lang="ts">
const me = useMe()
const center = useCenter()
const { data, pending, error, refresh } = useFetch('/api/books', { key: 'books' })
const items = computed(() => (data.value ?? []).map((b) => ({
  key: b.id, name: b.name, image: b.image, note: b.description ?? undefined, disabled: b.disabled, to: `/books/${b.id}`,
})))
const hello = computed(() => {
  const name = me.value?.profiles.find((p) => p.id === me.value?.profileId)?.name
  return name && !me.value?.guest ? `Xin chào, ${name}!` : 'Xin chào!'
})
</script>

<template>
  <TileList :title="hello" :subtitle="center.tagline" :items="items" :pending="pending" :error="error" @retry="refresh()" />
</template>
