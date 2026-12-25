import type { H3Event } from 'h3'

export interface Profile { id: number, name: string }
export interface SessionData {
  accessToken?: string
  refreshToken?: string
  guest?: boolean
  profiles?: Profile[]
  profileId?: number
}

/** Cookie mã hóa, JavaScript trên trang không đọc được token. */
export const appSession = (event: H3Event) =>
  useSession<SessionData>(event, {
    name: 'mingo',
    password: useRuntimeConfig(event).sessionPassword,
    maxAge: 60 * 60 * 24 * 30,
    cookie: { httpOnly: true, sameSite: 'lax', secure: !import.meta.dev, path: '/' },
  })

export async function requireProfile(event: H3Event): Promise<number> {
  const { data } = await appSession(event)
  if (!data.profileId) throw createError({ statusCode: 401, message: 'Bạn chưa đăng nhập' })
  return data.profileId
}

export function idParam(event: H3Event): number {
  const id = Number(getRouterParam(event, 'id'))
  if (!Number.isSafeInteger(id) || id < 1) throw createError({ statusCode: 400, message: 'Mã không hợp lệ' })
  return id
}

export const publicSession = (data: SessionData) => ({
  guest: !!data.guest,
  profiles: data.profiles ?? [],
  profileId: data.profileId ?? null,
})
