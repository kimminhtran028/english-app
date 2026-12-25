export default defineEventHandler(async (event) => {
  const { data } = await appSession(event)
  return data.accessToken ? publicSession(data) : null
})
