export default defineEventHandler(async (event) => getBooks(event, await requireProfile(event)))
