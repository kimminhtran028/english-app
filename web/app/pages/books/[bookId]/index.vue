<script setup lang="ts">
const { bookId } = useRoute().params as { bookId: string }
const { data, pending, error, refresh } = useFetch(() => `/api/books/${bookId}/units`)
const items = computed(() => (data.value ?? []).map((u, n) => ({
  key: u.id, name: `Unit ${n + 1}: ${u.name}`, image: u.image, disabled: u.disabled,
  note: u.completed ? 'Đã hoàn thành' : undefined, to: `/books/${bookId}/units/${u.id}`,
})))
</script>

<template>
  <TileList title="Chọn Unit" back="/books" :items="items" :pending="pending" :error="error" @retry="refresh()" />
</template>
