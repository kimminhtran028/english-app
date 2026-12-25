// Lấy ảnh/âm thanh hộ trình duyệt vì kho hiện tại chưa bật CORS.
// Bật CORS trên kho mới rồi thì bỏ được tệp này, đỡ tốn băng thông máy chủ web.
export default defineEventHandler(async (event) => {
  const path = event.path.slice('/media/'.length)
  const range = getHeader(event, 'range') // Safari bắt buộc khi phát âm thanh
  const res = await fetch(`${useRuntimeConfig(event).mediaUrl}/${path}`, { headers: range ? { range } : {} })
  const type = res.headers.get('content-type') ?? ''
  if (!res.ok || !/^(image|audio|video)\/|^application\/(octet-stream|json)/.test(type)) {
    await res.body?.cancel()
    throw createError({ statusCode: res.ok ? 415 : res.status })
  }
  setResponseStatus(event, res.status)
  // fetch đã giải nén nội dung, nên không chuyển tiếp độ dài khi có nén.
  const names = ['content-type', 'content-range', 'accept-ranges', 'etag', 'last-modified']
  if (!res.headers.get('content-encoding')) names.push('content-length')
  for (const name of names) {
    const value = res.headers.get(name)
    if (value) setHeader(event, name, value)
  }
  setHeader(event, 'cache-control', 'public, max-age=86400')
  setHeader(event, 'x-content-type-options', 'nosniff')
  setHeader(event, 'content-security-policy', "default-src 'none'; style-src 'unsafe-inline'")
  return res.body
})
