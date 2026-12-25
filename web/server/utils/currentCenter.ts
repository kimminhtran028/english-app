import type { H3Event } from 'h3'

/** Nơi DUY NHẤT quyết định request thuộc trung tâm nào. Mỗi bản cài đặt phục vụ
 *  một trung tâm; sau này chạy chung thì đổi hàm này để tra theo tên miền. */
export const centerSlug = (event: H3Event) => useRuntimeConfig(event).center || 'default'

export async function currentCenter(event: H3Event): Promise<Center> {
  try {
    return await loadCenter(centerSlug(event))
  } catch (e: any) {
    console.error('[center]', e.message)
    throw createError({ statusCode: 500, message: 'Cấu hình trung tâm bị lỗi, vui lòng báo quản trị viên' })
  }
}
