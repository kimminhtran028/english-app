<script setup lang="ts">
const { bookId } = useRoute().params as { bookId: string }
const { data: books } = useFetch('/api/books', { key: 'books' })
const { data, pending, error, refresh } = useFetch(() => `/api/books/${bookId}/units`)
const book = computed(() => books.value?.find((b) => b.id === Number(bookId)))
const items = computed(() => (data.value ?? []).map((u, n) => ({
  key: u.id, name: u.name, image: u.image, disabled: u.disabled, badge: `Unit ${n + 1}`,
  done: u.completed, to: `/books/${bookId}/units/${u.id}`,
})))
</script>

<template>
  <TileList
    :title="book?.name ?? 'Chọn Unit'" subtitle="Chọn một Unit để bắt đầu nhé" back="/books"
    :items="items" :pending="pending" :error="error" @retry="refresh()"
  />
</template>
