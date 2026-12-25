export default defineEventHandler(async (event) => {
  await requireProfile(event)
  const { audioBase64, refText, coreType } = (await readBody(event)) ?? {}
  if (
    typeof audioBase64 !== 'string' || audioBase64.length > 3_000_000 // ~70 giây ghi âm
    || typeof refText !== 'string' || !refText.trim() || refText.length > 500
    || typeof coreType !== 'string' || !/^[\w.]{1,40}$/.test(coreType)
  ) throw createError({ statusCode: 400, message: 'Bản ghi âm không hợp lệ' })
  return evaluateSpeech(event, { audioBase64, refText, coreType })
})
