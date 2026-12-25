<script setup lang="ts">
const { data, pending, error, refresh } = useFetch('/api/books', { key: 'books' })
const items = computed(() => (data.value ?? []).map((b) => ({
  key: b.id, name: b.name, image: b.image, note: b.description ?? undefined, disabled: b.disabled, to: `/books/${b.id}`,
})))
</script>

<template>
  <TileList title="Sách của em" :items="items" :pending="pending" :error="error" @retry="refresh()" />
</template>
