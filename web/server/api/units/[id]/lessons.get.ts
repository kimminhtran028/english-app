export default defineEventHandler(async (event) =>
  applyLessons(await getLessons(event, idParam(event), await requireProfile(event)), await currentCenter(event)))
