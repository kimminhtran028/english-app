import assert from 'node:assert/strict'
import { resolve } from 'node:path'
import { test } from 'node:test'
import { applyGames, applyLessons, applyOverrides, assetPath, centerDirs, loadCenter, mergeDeep } from '../server/utils/center.ts'

const game = { gameItemId: 652, gameId: 14, gameTitle: 'Read and match ', content: { items: [1, 2, 3], hint: 'x' } }

test('mergeDeep gộp object, thay hẳn mảng, giữ phần không khai báo', () => {
  assert.deepEqual(mergeDeep({ a: { x: 1, y: 2 }, b: [1, 2] }, { a: { y: 3 }, b: [9] }), { a: { x: 1, y: 3 }, b: [9] })
})

test('applyOverrides đè thông tin và ẩn mục', () => {
  const items = [{ id: 1, name: 'A', image: null }, { id: 2, name: 'B', image: 'b' }]
  assert.deepEqual(applyOverrides(items, { 1: { hidden: true }, 2: { name: 'Mới' } }), [{ id: 2, name: 'Mới', image: 'b' }])
})

test('applyLessons lấy bìa theo thứ tự, mã bài thắng', () => {
  const center = { name: '', gameItems: {}, lessonCovers: ['c1', 'c2'], lessons: { 8: { image: 'riêng' } } }
  const out = applyLessons([{ id: 7, image: 'gốc' }, { id: 8, image: null }, { id: 9, image: 'gốc' }], center)
  assert.deepEqual(out.map((l) => l.image), ['c1', 'riêng', 'gốc'])
})

test('applyGames: câu thắng loại game, content chỉ thay khóa được khai báo', () => {
  const center = {
    name: '', games: { 14: { name: 'Loại', description: 'mô tả', image: 'i' } },
    gameItems: { 652: { name: 'Câu', content: { items: [1] } } },
  }
  const [g] = applyGames([game], center)
  assert.equal(g?.name, 'Câu')
  assert.equal(g?.description, 'mô tả')
  assert.deepEqual(g?.content, { items: [1], hint: 'x' })
  assert.equal(applyGames([game], { name: '', gameItems: {} })[0]?.name, 'Read and match')
  assert.deepEqual(applyGames([game], { name: '', gameItems: {}, games: { 14: { hidden: true } } }), [])
})

test('đường dẫn không thoát khỏi thư mục trung tâm', () => {
  assert.throws(() => centerDirs('../x'))
  assert.equal(assetPath('centers/a', '../center.json'), null)
  assert.equal(assetPath('centers/a', 'covers/x.webp'), resolve('centers/a/assets/covers/x.webp'))
})

test('trung tâm mẫu kế thừa bản mặc định', async () => {
  const c = await loadCenter('sunny-kids')
  assert.equal(c.name, 'Sunny Kids English')
  assert.equal(c.games?.[14]?.name, 'Nối từ siêu tốc')
  assert.match(c.games?.[14]?.image ?? '', /game-14/)
  await assert.rejects(loadCenter('khong-co'))
})
