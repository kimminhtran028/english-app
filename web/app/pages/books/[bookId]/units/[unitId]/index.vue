<script setup lang="ts">
const { bookId, unitId } = useRoute().params as { bookId: string, unitId: string }
const { data, pending, error, refresh } = useFetch(() => `/api/units/${unitId}/lessons`)
const items = computed(() => (data.value ?? []).map((l) => ({
  key: l.id, name: l.name, image: l.image, note: l.score == null ? undefined : `Điểm: ${l.score}`,
  to: `/books/${bookId}/units/${unitId}/lessons/${l.id}`,
})))
</script>

<template>
  <TileList title="Chọn bài học" :back="`/books/${bookId}`" :items="items" :pending="pending" :error="error" @retry="refresh()" />
</template>
