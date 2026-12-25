// Nơi DUY NHẤT biết địa chỉ API của máy chủ dữ liệu. Khi chuyển sang máy chủ
// mới chỉ cần sửa tệp này và mapping.ts; trang web và game không đổi.
import type { H3Event } from 'h3'

interface CallOptions {
  method?: 'GET' | 'POST'
  query?: Record<string, string | number>
  body?: Record<string, any> | FormData
  headers?: Record<string, string>
  timeout?: number
}

const PAGE = { startRecord: 0, pageSize: 200 }

const call = (event: H3Event, path: string, options: CallOptions = {}) =>
  $fetch<any>(path, { baseURL: useRuntimeConfig(event).backendUrl, timeout: 30_000, retry: 0, ...options })

const isRejected = (e: any) => e?.statusCode >= 400 && e?.statusCode < 500
const unavailable = (e: any) => {
  console.error('[backend]', e?.statusCode ?? '', e?.message)
  return createError({ statusCode: 502, message: 'Máy chủ đang bận, vui lòng thử lại' })
}

async function startSession(event: H3Event, data: any, guest: boolean) {
  const profiles = (data?.userInfo?.profiles ?? []).map((p: any) => ({ id: p.profileId, name: p.displayName }))
  const main = data?.userInfo?.profiles?.find((p: any) => p.profileType === 'MAIN')
  const session = await appSession(event)
  await session.update({
    accessToken: data.accessToken,
    refreshToken: data.refreshToken,
    guest,
    profiles,
    profileId: main?.profileId ?? profiles[0]?.id,
  })
  return publicSession(session.data)
}

export async function login(event: H3Event, loginName: string, password: string) {
  try {
    const res = await call(event, '/v1/app/login', { method: 'POST', body: { loginName, password } })
    if (!res?.data?.accessToken) throw Object.assign(new Error('no token'), { statusCode: 401 })
    return await startSession(event, res.data, false)
  } catch (e) {
    if (isRejected(e)) throw createError({ statusCode: 401, message: 'Sai tài khoản hoặc mật khẩu' })
    throw unavailable(e)
  }
}

export async function loginGuest(event: H3Event) {
  try {
    return await startSession(event, (await call(event, '/v1/app/login/guest', { method: 'POST' })).data, true)
  } catch (e) {
    throw unavailable(e)
  }
}

async function renew(event: H3Event) {
  const session = await appSession(event)
  // Phiên khách chỉ sống 15 phút; xin phiên mới để không ngắt bài đang chơi.
  if (session.data.guest) return void (await loginGuest(event))
  try {
    const { data } = await call(event, '/v1/app/refresh-token', {
      method: 'POST',
      body: { token: session.data.refreshToken },
    })
    await session.update({ accessToken: data.accessToken, refreshToken: data.refreshToken })
  } catch (e) {
    if (!isRejected(e)) throw unavailable(e)
    await session.clear()
    throw createError({ statusCode: 401, message: 'Phiên đăng nhập đã hết hạn' })
  }
}

/** Gọi API có đăng nhập; token hết hạn thì tự làm mới rồi gọi lại một lần. */
async function authed(event: H3Event, path: string, options: CallOptions = {}) {
  const send = async () => {
    const { accessToken } = (await appSession(event)).data
    if (!accessToken) throw createError({ statusCode: 401, message: 'Bạn chưa đăng nhập' })
    return call(event, path, { ...options, headers: { Authorization: `Bearer ${accessToken}` } })
  }
  let res
  try {
    res = await send()
  } catch (e: any) {
    if (e?.statusCode !== 401) throw unavailable(e)
    await renew(event)
    res = await send().catch((e2) => { throw unavailable(e2) })
  }
  return rewriteMedia(res, useRuntimeConfig(event).mediaUrl)
}

export const getBooks = async (event: H3Event, profileId: number) =>
  listOf((await authed(event, '/v1/app-book', { query: { ...PAGE, profileId } })).data).map(toBook)

export const getUnits = async (event: H3Event, bookId: number, profileId: number) =>
  listOf((await authed(event, `/v1/app-book-unit/${bookId}`, { query: { ...PAGE, profileId } })).data).map(toUnit)

export const getLessons = async (event: H3Event, unitId: number, profileId: number) =>
  listOf((await authed(event, `/v1/app-lesson/get-lesson-by-unit/${unitId}`, { query: { ...PAGE, profileId } })).data).map(toLesson)

export const getGames = async (event: H3Event, lessonId: number) =>
  listOf((await authed(event, `/v1/app-game/get-game-item-by-lesson/${lessonId}`)).data).map(toGame)

export const saveScore = async (event: H3Event, lessonId: number, body: Record<string, any>) =>
  (await authed(event, `/v1/app-lesson/save-score-lesson/${lessonId}`, { method: 'POST', body })).data

export function evaluateSpeech(event: H3Event, input: { audioBase64: string, refText: string, coreType: string }) {
  const body = new FormData()
  for (const [k, v] of Object.entries(input)) body.append(k, v)
  return authed(event, '/v1/app/speech/evaluate', { method: 'POST', body, timeout: 60_000 })
}
