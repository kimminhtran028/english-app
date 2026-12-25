# english-app

Web học tiếng Anh bằng game: sách → unit → bài học → chơi game → lưu điểm.

- `games/`: 30 màn hình game viết bằng Flutter, build ra web, chạy trong iframe. Không tự gọi máy chủ dữ liệu.
- `web/`: trang web Nuxt. Phần `server/` đứng giữa trình duyệt và máy chủ dữ liệu.

## Chạy trên máy

Cần Node 22 trở lên và Flutter 3.47.

```
cd web
npm install
copy .env.example .env      (rồi điền NUXT_SESSION_PASSWORD)
npm run build:games         (chạy lại mỗi khi sửa thư mục games)
npm run dev                 (mở http://localhost:3000)
```

Kiểm tra: `npm test` và `npm run typecheck`. Bản chạy thật: `npm run build` rồi `npm start`.

Thử riêng vài game trong một bài: thêm `?games=14,7` (mã game) vào địa chỉ bài học.

## Đổi sang máy chủ mới

1. Đổi `NUXT_BACKEND_URL` và `NUXT_MEDIA_URL` trong `.env`.
2. Nếu API mới khác định dạng, sửa `web/server/utils/backend.ts` (địa chỉ API) và
   `web/server/utils/mapping.ts` (tên trường). Trang web và game không phải sửa.

## Trang web và game nói chuyện thế nào

Qua `postMessage`, cùng tên miền:

| Chiều | Tin nhắn | Nội dung |
|---|---|---|
| game → web | `mingo.ready` | game đã tải xong |
| web → game | `mingo.init` | `games` (danh sách game của bài), `speechUrl` |
| game → web | `mingo.gameStart` | `index`, `total`, `gameId` |
| game → web | `mingo.gameComplete` | `gameItemId`, `score` (0–10), `userAnswer`, `speechData` |
| game → web | `mingo.lessonComplete` | `startedAt`, `spentSeconds`, `results` |

## Cần biết

- Ghi âm chỉ chạy trên HTTPS (hoặc localhost).
- Game không tự chấm điểm thì tính 10 khi chơi xong, giống app.
- Tài khoản chơi thử không lưu điểm.
- `/media/**` lấy ảnh và âm thanh hộ trình duyệt vì kho hiện tại chưa bật CORS.
