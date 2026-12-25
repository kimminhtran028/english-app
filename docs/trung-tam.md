# Tùy chỉnh theo trung tâm

## Đang có

Mỗi bản cài đặt phục vụ một trung tâm. `NUXT_CENTER` trong `web/.env` là tên thư mục trong
`web/centers/`. Trung tâm chỉ khai báo phần muốn đổi; phần còn lại lấy từ `centers/default/`.
Sửa tệp xong tải lại trang là thấy, không cần build. Không có gì được ghi vào database.

```
web/centers/<tên>/
  center.json      nhận diện, tên, mô tả, ảnh bìa
  game-data.json   dữ liệu từng câu (không bắt buộc)
  assets/          ảnh và âm thanh riêng, địa chỉ là /center/<đường dẫn>
```

Khi cài cho khách, chép kèm `centers/default/` và thư mục của khách đó, cạnh `.output/`;
chạy lệnh từ thư mục `web`. Không chép thư mục của trung tâm khác.

### center.json

| Khóa | Nội dung |
|---|---|
| `name`, `tagline`, `logo` | tên, câu giới thiệu, ảnh logo |
| `background`, `mascot` | hình nền trang, linh vật (`null` để bỏ) |
| `theme` | `primary` (màu chính, nên đủ đậm để chữ trắng đọc được), `accent`, `highlight` (nên sáng) |
| `books`, `units`, `lessons` | theo mã: `name`, `description` (chỉ sách), `image`, `hidden` |
| `lessonCovers` | ảnh bìa bài học theo thứ tự bài trong unit |
| `games` | theo `gameId` (loại game): `name`, `description`, `image`, `hidden` |

Đổi nhanh một ảnh: đặt tệp cùng tên vào `assets/`, ví dụ `assets/covers/game-14.webp`
hoặc `assets/covers/book-1.webp`. Ảnh bìa ngang 16:9, nên 960×540 trở lên.

### game-data.json

Theo `gameItemId` (từng câu trong bài). Nhận `name`, `description`, `image`, `hidden`, `content`.
`content` thay theo khóa ngoài cùng: khai báo `items` là thay cả danh sách, khóa khác giữ nguyên.
Ảnh và âm thanh: `/center/...` (của trung tâm) hoặc `/media/...` (kho chung).
Chưa thêm được câu mới, vì điểm phải lưu theo `gameItemId` có sẵn trên máy chủ.

Tra mã và nội dung hiện có (chỉ đọc; trang web phải đang chạy):

```
npm run center:export -- noi-dung.json
```

Mẫu để xem: `centers/sunny-kids/`. Đặt `NUXT_CENTER=sunny-kids` rồi chạy lại web.

## Ghi chú cho sau này: quản lý trung tâm và `center_id`

**Chưa làm, chưa đụng database.** Đề xuất khi có máy chủ mới:

- Bảng `center`: `center_id`, `code` (trùng tên thư mục hiện nay), `name`, `domain`, `status`,
  `config` (nội dung `center.json`), ngày hết hạn gói.
- Bảng tùy chỉnh `center_override`: `center_id`, `target_type` (book, unit, lesson, game, game_item),
  `target_id`, `data`; khóa duy nhất trên ba cột đầu. Nội dung gốc giữ nguyên, dùng chung cho mọi trung tâm.
- Thêm `center_id` vào: tài khoản, hồ sơ học viên, điểm và lịch sử học, tệp tải lên.
  Dữ liệu cũ gán vào một trung tâm mặc định trước, rồi mới bắt buộc có giá trị.
- Nội dung trung tâm tự soạn: `center_id` trên sách, unit, bài, game_item; để trống nghĩa là dùng chung.
- Máy chủ phải tự lấy `center_id` từ phiên đăng nhập hoặc tên miền và lọc mọi truy vấn theo đó,
  không tin mã do trình duyệt gửi lên. Hiện tại tài khoản **chưa** tách theo trung tâm.
- Trang quản trị để trung tâm tự sửa, thay cho việc sửa tệp.

Phía web, khi có API chỉ cần đổi `server/utils/currentCenter.ts`; cách gộp dữ liệu giữ nguyên.
