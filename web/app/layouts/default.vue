<script setup lang="ts">
const me = useMe()
const center = useCenter()

async function logout() {
  await $fetch('/api/auth/logout', { method: 'POST' })
  me.value = null
  await navigateTo('/login')
}
async function switchProfile(e: Event) {
  me.value = await $fetch('/api/auth/profile', {
    method: 'PUT',
    body: { profileId: Number((e.target as HTMLSelectElement).value) },
  })
  reloadNuxtApp({ path: '/books' })
}
</script>

<template>
  <header v-if="me" class="bar">
    <NuxtLink to="/books" class="brand">
      <img v-if="center.logo" :src="center.logo" alt="">
      {{ center.name }}
    </NuxtLink>
    <select v-if="me.profiles.length > 1" aria-label="Chọn học viên" :value="me.profileId" @change="switchProfile">
      <option v-for="p in me.profiles" :key="p.id" :value="p.id">{{ p.name }}</option>
    </select>
    <span v-else class="who">{{ me.guest ? 'Chơi thử' : me.profiles[0]?.name }}</span>
    <button class="ghost" @click="logout">{{ me.guest ? 'Đăng nhập' : 'Đăng xuất' }}</button>
  </header>
  <main><slot /></main>
</template>
