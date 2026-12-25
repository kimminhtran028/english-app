<script setup lang="ts">
const { bookId, unitId } = useRoute().params as { bookId: string, unitId: string }
const { data: units } = useFetch(() => `/api/books/${bookId}/units`)
const { data, pending, error, refresh } = useFetch(() => `/api/units/${unitId}/lessons`)
const unit = computed(() => units.value?.find((u) => u.id === Number(unitId)))
const items = computed(() => (data.value ?? []).map((l) => ({
  key: l.id, name: l.name, image: l.image, note: l.score == null ? 'Chưa chơi' : `Điểm: ${l.score}/10`,
  done: l.score != null, to: `/books/${bookId}/units/${unitId}/lessons/${l.id}`,
})))
</script>

<template>
  <TileList
    :title="unit?.name ?? 'Chọn bài học'" subtitle="Hôm nay mình học bài nào?" :back="`/books/${bookId}`"
    :items="items" :pending="pending" :error="error" @retry="refresh()"
  />
</template>
