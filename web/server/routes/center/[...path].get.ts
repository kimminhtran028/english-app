// Ảnh và âm thanh riêng của trung tâm (centers/<tên>/assets). Không có thì lấy
// bản mặc định, nên trung tâm chỉ cần bỏ tệp cùng tên là thay được ảnh.
import { createReadStream } from 'node:fs'
import { stat } from 'node:fs/promises'
import { extname } from 'node:path'

const TYPES: Record<string, string> = {
  '.webp': 'image/webp', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif',
  '.svg': 'image/svg+xml', '.mp3': 'audio/mpeg', '.m4a': 'audio/mp4', '.wav': 'audio/wav', '.json': 'application/json',
}

export default defineEventHandler(async (event) => {
  const path = getRouterParam(event, 'path', { decode: true }) ?? ''
  const type = TYPES[extname(path).toLowerCase()]
  for (const dir of type ? centerDirs(centerSlug(event)) : []) {
    const file = assetPath(dir, path)
    const info = file && await stat(file).catch(() => null)
    if (!file || !info || !info.isFile()) continue
    setHeader(event, 'content-type', type!)
    setHeader(event, 'cache-control', 'public, max-age=300')
    setHeader(event, 'x-content-type-options', 'nosniff')
    setHeader(event, 'content-security-policy', "default-src 'none'; style-src 'unsafe-inline'")
    setHeader(event, 'accept-ranges', 'bytes')
    // Safari bắt buộc có Range khi phát âm thanh.
    const m = /^bytes=(\d+)-(\d*)$/.exec(getHeader(event, 'range') ?? '')
    const start = m ? Number(m[1]) : 0
    const end = m?.[2] ? Math.min(Number(m[2]), info.size - 1) : info.size - 1
    if (m && start > end) throw createError({ statusCode: 416 })
    if (m) {
      setResponseStatus(event, 206)
      setHeader(event, 'content-range', `bytes ${start}-${end}/${info.size}`)
    }
    setHeader(event, 'content-length', end - start + 1)
    return sendStream(event, createReadStream(file, { start, end }))
  }
  throw createError({ statusCode: 404 })
})
