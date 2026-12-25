export default defineEventHandler(async (event) => getLessons(event, idParam(event), await requireProfile(event)))
