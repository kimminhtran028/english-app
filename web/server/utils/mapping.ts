// Đổi dữ liệu của máy chủ hiện tại sang định dạng riêng của web.

type Raw = Record<string, any>

export const listOf = (data: any): Raw[] => (Array.isArray(data) ? data : data?.listData ?? [])

/** Đưa mọi link kho ảnh/âm thanh về /media/ để trình duyệt không chặn vì khác tên miền. */
export function rewriteMedia<T>(value: T, mediaUrl: string): T {
  if (!mediaUrl || value == null) return value
  return JSON.parse(JSON.stringify(value).replaceAll(`${mediaUrl.replace(/\/$/, '')}/`, '/media/'))
}

export const toBook = (b: Raw) => ({
  id: b.bookId as number,
  name: b.bookName as string,
  image: (b.bookImage ?? null) as string | null,
  description: (b.description ?? null) as string | null,
  disabled: b.isDisabled === 'Y',
})

export const toUnit = (u: Raw) => ({
  id: u.unitId as number,
  name: u.unitName as string,
  image: (u.image ?? u.background ?? null) as string | null,
  completed: u.isFinish === true,
  disabled: u.isDisabled === 'Y',
})

export const toLesson = (l: Raw) => ({
  id: l.gameLessonId as number,
  name: l.name as string,
  image: (l.image ?? null) as string | null,
  score: (l.score ?? null) as number | null,
})

export const toGame = (g: Raw) => ({
  gameItemId: g.gameItemId as number,
  gameId: g.gameId as number,
  gameLessonId: g.gameLessonId as number,
  gameTitle: g.gameTitle as string,
  content: g.content,
  sortOrder: g.sortOrder as number,
})

/** Kiểm tra kết quả trình duyệt gửi lên. Trả null nếu sai định dạng. */
export function toScoreRequest(body: any, profileId: number) {
  const int = (v: unknown) => Number.isSafeInteger(v) && (v as number) >= 0
  if (!int(body?.startedAt) || !int(body?.spentSeconds)) return null
  if (!Array.isArray(body.results) || !body.results.length || body.results.length > 200) return null
  const details = []
  for (const r of body.results) {
    if (!int(r?.gameItemId) || !int(r.score) || r.score > 10) return null
    details.push({
      gameItemId: r.gameItemId,
      score: r.score,
      userAnswer: r.userAnswer == null ? null : String(r.userAnswer),
      speechData:
        r.speechData == null || typeof r.speechData === 'string' ? r.speechData ?? null : JSON.stringify(r.speechData),
      isCorrect: r.isCorrect !== false,
    })
  }
  return { profileId, startTime: body.startedAt, spentTime: body.spentSeconds, details }
}
