export default defineNuxtConfig({
  compatibilityDate: '2026-12-01',
  ssr: false, // toàn bộ trang nằm sau đăng nhập, không cần SEO
  css: ['@fontsource-variable/baloo-2', '@fontsource-variable/nunito', '~/assets/main.css'],
  app: {
    head: {
      htmlAttrs: { lang: 'vi' },
      meta: [{ name: 'viewport', content: 'width=device-width, initial-scale=1' }],
    },
  },
  // Ghi đè bằng biến môi trường, xem .env.example
  runtimeConfig: {
    backendUrl: '', // NUXT_BACKEND_URL
    mediaUrl: '', // NUXT_MEDIA_URL
    sessionPassword: '', // NUXT_SESSION_PASSWORD
    center: 'default', // NUXT_CENTER: tên thư mục trong centers/
  },
  routeRules: {
    // Tên tệp game không có mã băm nên luôn hỏi lại máy chủ (304 nếu chưa đổi).
    '/games/**': { headers: { 'cache-control': 'no-cache' } },
  },
  nitro: { compressPublicAssets: true },
})
