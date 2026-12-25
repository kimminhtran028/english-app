/** Phần nhận diện công khai, trang đăng nhập cũng cần nên không đòi phiên. */
export default defineEventHandler(async (event) => {
  const { name, tagline, logo, background, mascot, theme } = await currentCenter(event)
  return {
    name, tagline: tagline ?? '', logo: logo ?? null, background: background ?? null, mascot: mascot ?? null, theme: theme ?? {},
  }
})
