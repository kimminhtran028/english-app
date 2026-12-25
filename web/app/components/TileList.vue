<script setup lang="ts">
import { NuxtLink } from '#components'

const props = defineProps<{
  title: string
  subtitle?: string
  back?: string
  pending: boolean
  error?: unknown
  items: {
    key: number, name: string, image: string | null, to: string
    note?: string, badge?: string, done?: boolean, disabled?: boolean
  }[]
}>()
defineEmits<{ retry: [] }>()
const center = useCenter()

watch(() => props.error, (e: any) => {
  if (e?.statusCode !== 401) return
  useMe().value = null
  navigateTo('/login')
})
</script>

<template>
  <section class="hero">
    <div>
      <NuxtLink v-if="back" :to="back" class="back">← Quay lại</NuxtLink>
      <h1>{{ title }}</h1>
      <p v-if="subtitle">{{ subtitle }}</p>
    </div>
    <img v-if="center.mascot" :src="center.mascot" alt="" class="mascot">
  </section>
  <ul v-if="pending" class="tiles" aria-label="Đang tải">
    <li v-for="n in 6" :key="n" class="tile skeleton" />
  </ul>
  <p v-else-if="error" class="notice error" role="alert">
    {{ errorText(error) }} <button class="link" @click="$emit('retry')">Thử lại</button>
  </p>
  <p v-else-if="!items.length" class="notice">Chưa có nội dung.</p>
  <ul v-else class="tiles">
    <li v-for="i in items" :key="i.key">
      <component :is="i.disabled ? 'div' : NuxtLink" :to="i.disabled ? undefined : i.to" class="tile" :class="{ disabled: i.disabled }">
        <span class="thumb">
          <img v-if="i.image" :src="i.image" alt="" loading="lazy">
          <span v-else class="noimage" aria-hidden="true">{{ i.name.slice(0, 1) }}</span>
          <span v-if="i.badge" class="badge">{{ i.badge }}</span>
          <span v-if="i.disabled" class="lock" aria-hidden="true">🔒</span>
          <span v-if="i.done" class="badge done">✓ Xong</span>
        </span>
        <span class="info">
          <strong>{{ i.name }}</strong>
          <small v-if="i.disabled">Chưa mở</small>
          <small v-else-if="i.note">{{ i.note }}</small>
        </span>
      </component>
    </li>
  </ul>
</template>
