<script setup lang="ts">
const route = useRoute()
const { bookId, unitId, lessonId } = route.params as Record<string, string>
const back = `/books/${bookId}/units/${unitId}`
const me = useMe()

const { data: games, error, refresh } = useFetch(() => `/api/lessons/${lessonId}/games`)
// ?games=14,7 chỉ chạy các game có mã này, dùng khi kiểm thử
const only = String(route.query.games ?? '').split(',').filter(Boolean).map(Number)

const frame = useTemplateRef('frame')
const ready = ref(false)
const progress = ref({ index: 0, total: 0 })
const outcome = ref<any>()
const saving = ref<'saving' | 'saved' | 'failed' | 'guest'>()

function sendLesson() {
  if (!ready.value || !games.value) return
  const list = only.length ? games.value.filter((g) => only.includes(g.gameId)) : games.value
  // Game nhận biết ảnh mạng qua "http" ở đầu nên cần địa chỉ đầy đủ.
  const full = JSON.parse(JSON.stringify(list).replaceAll('"/media/', `"${location.origin}/media/`))
  frame.value?.contentWindow?.postMessage({ type: 'mingo.init', games: full, speechUrl: '/api/speech/evaluate' }, location.origin)
}
watch([ready, games], sendLesson)

async function save() {
  if (me.value?.guest) return void (saving.value = 'guest')
  saving.value = 'saving'
  try {
    await $fetch(`/api/lessons/${lessonId}/results`, { method: 'POST', body: outcome.value })
    saving.value = 'saved'
  } catch {
    saving.value = 'failed'
  }
}

function onMessage(e: MessageEvent) {
  if (e.origin !== location.origin || e.source !== frame.value?.contentWindow) return
  if (e.data?.type === 'mingo.ready') ready.value = true
  if (e.data?.type === 'mingo.gameStart') progress.value = e.data
  if (e.data?.type === 'mingo.lessonComplete') {
    const { startedAt, spentSeconds, results } = e.data
    outcome.value = { startedAt, spentSeconds, results }
    if (results.length) save()
  }
}
onMounted(() => addEventListener('message', onMessage))
onBeforeUnmount(() => removeEventListener('message', onMessage))

const average = computed(() => {
  const r = outcome.value?.results ?? []
  return r.length ? Math.round((r.reduce((s: number, x: any) => s + x.score, 0) / r.length) * 10) / 10 : 0
})
function replay() {
  outcome.value = saving.value = undefined
  sendLesson()
}
</script>

<template>
  <div class="play">
    <div class="playbar">
      <NuxtLink :to="back">← Thoát</NuxtLink>
      <span v-if="progress.total && !outcome">Game {{ progress.index + 1 }}/{{ progress.total }}</span>
    </div>
    <p v-if="error" class="error" role="alert">
      {{ errorText(error) }} <button class="link" @click="refresh()">Thử lại</button>
    </p>
    <div v-else class="stage">
      <iframe ref="frame" src="/games/index.html" title="Trò chơi tiếng Anh" allow="microphone; autoplay" />
      <div v-if="!progress.total && !outcome" class="cover">Đang mở bài học…</div>
      <div v-if="outcome" class="cover">
        <template v-if="outcome.results.length">
          <h1>Hoàn thành!</h1>
          <p>Điểm trung bình: <strong>{{ average }}/10</strong></p>
          <p v-if="saving === 'saving'">Đang lưu điểm…</p>
          <p v-if="saving === 'saved'">Đã lưu điểm.</p>
          <p v-if="saving === 'guest'">Chơi thử không lưu điểm.</p>
          <p v-if="saving === 'failed'" class="error" role="alert">
            Chưa lưu được điểm. <button class="link" @click="save">Lưu lại</button>
          </p>
        </template>
        <p v-else>Bài học này chưa có game.</p>
        <button v-if="outcome.results.length" class="primary" @click="replay">Chơi lại</button>
        <NuxtLink :to="back">Về danh sách bài</NuxtLink>
      </div>
    </div>
  </div>
</template>
