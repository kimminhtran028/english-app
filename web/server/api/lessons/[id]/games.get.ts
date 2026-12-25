export default defineEventHandler(async (event) => applyGames(await getGames(event, idParam(event)), await currentCenter(event)))
