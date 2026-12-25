export default defineEventHandler(async (event) => {
  const { loginName, password } = (await readBody(event)) ?? {}
  if (typeof loginName !== 'string' || typeof password !== 'string' || !loginName.trim() || !password) {
    throw createError({ statusCode: 400, message: 'Vui lòng nhập tài khoản và mật khẩu' })
  }
  return login(event, loginName.trim(), password)
})
