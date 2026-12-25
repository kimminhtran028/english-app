export default defineEventHandler(async (event) => getUnits(event, idParam(event), await requireProfile(event)))
