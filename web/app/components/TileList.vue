<script setup lang="ts">
import { NuxtLink } from '#components'

const props = defineProps<{
  title: string
  back?: string
  pending: boolean
  error?: unknown
  items: { key: number, name: string, image: string | null, to: string, note?: string, disabled?: boolean }[]
}>()
defineEmits<{ retry: [] }>()

watch(() => props.error, (e: any) => {
  if (e?.statusCode !== 401) return
  useMe().value = null
  navigateTo('/login')
})
</script>

<template>
  <NuxtLink v-if="back" :to="back" class="back">← Quay lại</NuxtLink>
  <h1>{{ title }}</h1>
  <p v-if="pending">Đang tải…</p>
  <p v-else-if="error" class="error" role="alert">
    {{ errorText(error) }} <button class="link" @click="$emit('retry')">Thử lại</button>
  </p>
  <p v-else-if="!items.length">Chưa có nội dung.</p>
  <ul v-else class="tiles">
    <li v-for="i in items" :key="i.key">
      <component :is="i.disabled ? 'div' : NuxtLink" :to="i.to" class="card tile" :class="{ disabled: i.disabled }">
        <img v-if="i.image" :src="i.image" alt="" loading="lazy">
        <div v-else class="noimage" aria-hidden="true">{{ i.name.slice(0, 1) }}</div>
        <strong>{{ i.name }}</strong>
        <small v-if="i.note">{{ i.note }}</small>
      </component>
    </li>
  </ul>
</template>
