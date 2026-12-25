// Xuất toàn bộ mã và nội dung đang hiển thị ra tệp JSON để tra khi soạn
// centers/<tên>/. Chỉ đọc, bằng tài khoản chơi thử; trang web phải đang chạy.
//   npm run center:export -- noi-dung.json [http://localhost:3000]
import { writeFileSync } from 'node:fs'

const [file = 'noi-dung.json', site = 'http://localhost:3000'] = process.argv.slice(2)
let cookie = ''
async function call(path, method = 'GET') {
  const res = await fetch(site + path, { method, headers: cookie ? { cookie } : {} })
  if (!res.ok) throw new Error(`${path}: ${res.status}`)
  const set = res.headers.getSetCookie().find((c) => c.startsWith('mingo='))
  if (set) cookie = set.split(';')[0]
  return res.json()
}

await call('/api/auth/guest', 'POST')
const books = await call('/api/books')
let games = 0
for (const book of books) {
  book.units = await call(`/api/books/${book.id}/units`)
  for (const unit of book.units) {
    unit.lessons = await call(`/api/units/${unit.id}/lessons`)
    for (const lesson of unit.lessons) {
      const list = await call(`/api/lessons/${lesson.id}/games`)
      lesson.games = list.map(({ gameItemId, gameId, name, description, content }) => ({ gameItemId, gameId, name, description, content }))
      games += list.length
    }
  }
  console.log(`${book.name}: ${book.units.length} unit`)
}
writeFileSync(file, JSON.stringify(books, null, 2))
console.log(`Đã ghi ${games} game vào ${file}`)
