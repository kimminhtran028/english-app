export default defineEventHandler(async (event) =>
  applyOverrides(await getBooks(event, await requireProfile(event)), (await currentCenter(event)).books))
