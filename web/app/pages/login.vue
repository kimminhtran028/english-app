<script setup lang="ts">
const me = useMe()
const center = useCenter()
const form = reactive({ loginName: '', password: '' })
const error = ref('')
const busy = ref(false)

async function enter(url: string, body?: object) {
  busy.value = true
  error.value = ''
  try {
    me.value = await $fetch<Me>(url, { method: 'POST', body })
    await navigateTo('/books')
  } catch (e) {
    error.value = errorText(e)
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <div class="welcome">
    <section class="pitch">
      <img v-if="center.logo" :src="center.logo" alt="" class="logo">
      <h1>{{ center.name }}</h1>
      <p>{{ center.tagline }}</p>
      <img v-if="center.mascot" :src="center.mascot" alt="" class="mascot">
    </section>
    <form class="card login" @submit.prevent="enter('/api/auth/login', form)">
      <h2>Đăng nhập</h2>
      <label>Tài khoản <input v-model="form.loginName" autocomplete="username" required></label>
      <label>Mật khẩu <input v-model="form.password" type="password" autocomplete="current-password" required></label>
      <p v-if="error" class="error" role="alert">{{ error }}</p>
      <button class="primary" :disabled="busy">Vào học</button>
      <button type="button" class="second" :disabled="busy" @click="enter('/api/auth/guest')">Chơi thử không cần tài khoản</button>
    </form>
  </div>
</template>
