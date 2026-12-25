export default defineEventHandler(async (event) => {
  await (await appSession(event)).clear()
  return { ok: true }
})
