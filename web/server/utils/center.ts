// Lớp tùy chỉnh theo trung tâm: đè tên, mô tả, ảnh bìa và dữ liệu game lên
// dữ liệu gốc của máy chủ. Không ghi gì vào database. Xem docs/trung-tam.md.
import { readFile } from 'node:fs/promises'
import { resolve, sep } from 'node:path'

type Json = Record<string, any>
export interface Override { name?: string, description?: string | null, image?: string | null, hidden?: boolean }
export interface GameOverride extends Override { content?: any }
export interface Center {
  name: string
  tagline?: string
  logo?: string | null
  background?: string | null
  mascot?: string | null
  theme?: Record<string, string>
  books?: Record<string, Override>
  units?: Record<string, Override>
  lessons?: Record<string, Override>
  lessonCovers?: string[]
  games?: Record<string, Override>
  gameItems: Record<string, GameOverride>
}

const isObject = (v: unknown): v is Json => typeof v === 'object' && v !== null && !Array.isArray(v)

/** Gộp sâu các object; mảng và giá trị đơn thì bản của trung tâm thay hẳn. */
export function mergeDeep(base: any, over: any): any {
  if (over === undefined) return base
  if (!isObject(base) || !isObject(over)) return over
  const out: Json = { ...base }
  for (const [k, v] of Object.entries(over)) out[k] = mergeDeep(base[k], v)
  return out
}

/** Các thư mục cần tra, trung tâm trước rồi mới tới mặc định. */
export function centerDirs(slug: string, root = 'centers'): string[] {
  if (!/^[a-z0-9][a-z0-9-]*$/.test(slug)) throw new Error(`NUXT_CENTER không hợp lệ: ${slug}`)
  return [...new Set([slug, 'default'])].map((s) => resolve(root, s))
}

async function readJson(file: string, required: boolean): Promise<Json> {
  let text
  try {
    text = await readFile(file, 'utf8')
  } catch (e: any) {
    if (e.code === 'ENOENT' && !required) return {}
    throw new Error(`Không đọc được ${file}: ${e.message}`)
  }
  try {
    return JSON.parse(text)
  } catch (e: any) {
    throw new Error(`Sai cú pháp JSON trong ${file}: ${e.message}`)
  }
}

/** Đọc lại mỗi lần gọi (tệp nhỏ), nên sửa xong tải lại trang là thấy. */
export async function loadCenter(slug: string, root?: string): Promise<Center> {
  let center: Json = {}
  let gameItems: Json = {}
  for (const dir of centerDirs(slug, root).reverse()) {
    center = mergeDeep(center, await readJson(resolve(dir, 'center.json'), true))
    gameItems = mergeDeep(gameItems, await readJson(resolve(dir, 'game-data.json'), false))
  }
  return { ...center, gameItems } as Center
}

/** Đường dẫn tệp trong thư mục assets, hoặc null nếu cố thoát ra ngoài. */
export function assetPath(dir: string, path: string): string | null {
  const base = resolve(dir, 'assets')
  const file = resolve(base, path)
  return file.startsWith(base + sep) ? file : null
}

function applyOne<T extends object>(item: T, over: Override = {}): T {
  const { name, description, image } = over
  return { ...item, ...Object.fromEntries(Object.entries({ name, description, image }).filter(([, v]) => v !== undefined)) }
}

export const applyOverrides = <T extends { id: number }>(items: T[], over: Record<string, Override> = {}): T[] =>
  items.filter((i) => !over[i.id]?.hidden).map((i) => applyOne(i, over[i.id]))

/** Ảnh bài học: theo mã bài nếu có, không thì theo thứ tự bài trong unit. */
export const applyLessons = <T extends { id: number, image: string | null }>(items: T[], center: Center): T[] =>
  applyOverrides(items.map((l, n) => ({ ...l, image: center.lessonCovers?.[n] ?? l.image })), center.lessons)

/** Tùy chỉnh cho từng câu (gameItemId) thắng tùy chỉnh cho loại game (gameId). */
export function applyGames<T extends { gameId: number, gameItemId: number, gameTitle: string, content: any }>(items: T[], center: Center) {
  return items.flatMap((g) => {
    const type = center.games?.[g.gameId] ?? {}
    const item = center.gameItems[g.gameItemId] ?? {}
    if (item.hidden ?? type.hidden) return []
    const info = applyOne(applyOne({ name: String(g.gameTitle ?? '').trim(), description: null as string | null, image: null as string | null }, type), item)
    // Chỉ gộp ở cấp ngoài cùng: đổi "items" là thay cả danh sách câu.
    const content = item.content === undefined ? g.content
      : isObject(g.content) && isObject(item.content) ? { ...g.content, ...item.content } : item.content
    return [{ ...g, ...info, gameTitle: info.name, content }]
  })
}
