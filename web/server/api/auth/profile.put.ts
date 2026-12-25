export default defineEventHandler(async (event) => {
  const { profileId } = (await readBody(event)) ?? {}
  const session = await appSession(event)
  if (!session.data.profiles?.some((p) => p.id === profileId)) {
    throw createError({ statusCode: 400, message: 'Hồ sơ không hợp lệ' })
  }
  await session.update({ profileId })
  return publicSession(session.data)
})
