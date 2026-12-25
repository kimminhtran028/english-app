export interface Me { guest: boolean, profiles: { id: number, name: string }[], profileId: number | null }

/** undefined: chưa hỏi máy chủ; null: chưa đăng nhập. */
export const useMe = () => useState<Me | null | undefined>('me', () => undefined)

export const errorText = (e: any): string => e?.data?.message || 'Không kết nối được, vui lòng thử lại'
