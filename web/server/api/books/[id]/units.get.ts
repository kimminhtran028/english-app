export default defineEventHandler(async (event) =>
  applyOverrides(await getUnits(event, idParam(event), await requireProfile(event)), (await currentCenter(event)).units))
