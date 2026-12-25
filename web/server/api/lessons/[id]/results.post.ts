export default defineEventHandler(async (event) => {
  const profileId = await requireProfile(event)
  const request = toScoreRequest(await readBody(event), profileId)
  if (!request) throw createError({ statusCode: 400, message: 'Kết quả không hợp lệ' })
  // Khách chơi thử dùng chung một hồ sơ nên không lưu điểm, giống app.
  if ((await appSession(event)).data.guest) return { saved: false }
  await saveScore(event, idParam(event), request)
  return { saved: true }
})
