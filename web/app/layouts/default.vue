<script setup lang="ts">
const me = useMe()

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
  <header class="bar">
    <NuxtLink to="/books" class="brand">Mingo English</NuxtLink>
    <template v-if="me">
      <select v-if="me.profiles.length > 1" aria-label="Chọn học viên" :value="me.profileId" @change="switchProfile">
        <option v-for="p in me.profiles" :key="p.id" :value="p.id">{{ p.name }}</option>
      </select>
      <span v-else>{{ me.guest ? 'Chơi thử' : me.profiles[0]?.name }}</span>
      <button class="link" @click="logout">{{ me.guest ? 'Đăng nhập' : 'Đăng xuất' }}</button>
    </template>
  </header>
  <main><slot /></main>
</template>
