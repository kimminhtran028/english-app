<script setup lang="ts">
const route = useRoute()
const { bookId, unitId, lessonId } = route.params as Record<string, string>
const back = `/books/${bookId}/units/${unitId}`
const me = useMe()
const center = useCenter()

const { data: lessons } = useFetch(() => `/api/units/${unitId}/lessons`)
const { data: games, error, refresh } = useFetch(() => `/api/lessons/${lessonId}/games`)
const lesson = computed(() => lessons.value?.find((l) => l.id === Number(lessonId)))
// ?games=14,7 chỉ chạy các game có mã này, dùng khi kiểm thử
const only = String(route.query.games ?? '').split(',').filter(Boolean).map(Number)

const playlist = computed(() =>
  only.length ? (games.value ?? []).filter((g) => only.includes(g.gameId)) : games.value ?? [])

const started = ref(false)
const frame = useTemplateRef('frame')
const ready = ref(false)
const progress = ref({ index: 0, total: 0, gameItemId: 0 })
const current = computed(() => playlist.value.find((g) => g.gameItemId === progress.value.gameItemId))
const outcome = ref<any>()
const saving = ref<'saving' | 'saved' | 'failed' | 'guest'>()

function sendLesson() {
  if (!ready.value || !games.value) return
  // name, description, image chỉ dành cho trang web; game đọc nhầm sẽ sai dữ liệu.
  const list = playlist.value.map(({ name, description, image, ...game }) => game)
  // Game nhận biết ảnh mạng qua "http" ở đầu nên cần địa chỉ đầy đủ.
  const full = JSON.parse(JSON.stringify(list).replace(/"\/(media|center)\//g, `"${location.origin}/$1/`))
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
  <div v-if="!started">
    <section class="hero">
      <div>
        <NuxtLink :to="back" class="back">← Quay lại</NuxtLink>
        <h1>{{ lesson?.name ?? 'Bài học' }}</h1>
        <p v-if="playlist.length">{{ playlist.length }} trò chơi đang chờ em</p>
        <button v-if="playlist.length" class="primary big" @click="started = true">▶ Bắt đầu chơi</button>
      </div>
      <img v-if="lesson?.image" :src="lesson.image" alt="" class="lessoncover">
    </section>
    <p v-if="error" class="notice error" role="alert">
      {{ errorText(error) }} <button class="link" @click="refresh()">Thử lại</button>
    </p>
    <p v-else-if="games && !playlist.length" class="notice">Bài học này chưa có game.</p>
    <ol v-else class="tiles games">
      <li v-for="(g, n) in playlist" :key="g.gameItemId" class="tile">
        <span class="thumb">
          <img v-if="g.image" :src="g.image" alt="" loading="lazy">
          <span v-else class="noimage" aria-hidden="true">{{ g.name.slice(0, 1) }}</span>
          <span class="badge">{{ n + 1 }}</span>
        </span>
        <span class="info">
          <strong>{{ g.name }}</strong>
          <small v-if="g.description">{{ g.description }}</small>
        </span>
      </li>
    </ol>
  </div>
  <div v-else class="play">
    <div class="playbar">
      <NuxtLink :to="back" class="back">← Thoát</NuxtLink>
      <template v-if="progress.total && !outcome">
        <strong>{{ current?.name }}</strong>
        <span class="count">{{ progress.index + 1 }}/{{ progress.total }}</span>
        <progress :value="progress.index" :max="progress.total" aria-label="Tiến độ bài học" />
      </template>
    </div>
    <div class="stage">
      <iframe ref="frame" src="/games/index.html" title="Trò chơi tiếng Anh" allow="microphone; autoplay" />
      <div v-if="!progress.total && !outcome" class="cover">
        <img v-if="center.mascot" :src="center.mascot" alt="" class="mascot">
        Đang mở bài học…
      </div>
      <div v-if="outcome" class="cover">
        <template v-if="outcome.results.length">
          <img v-if="center.mascot" :src="center.mascot" alt="" class="mascot">
          <h1>Hoàn thành!</h1>
          <p class="stars" aria-hidden="true"><span v-for="n in 3" :key="n" :class="{ on: average >= n * 3 }">★</span></p>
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
