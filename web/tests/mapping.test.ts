import assert from 'node:assert/strict'
import { test } from 'node:test'
import { listOf, rewriteMedia, toScoreRequest } from '../server/utils/mapping.ts'

const result = { gameItemId: 5, gameId: 14, score: 10, userAnswer: null, speechData: null, isCorrect: true }
const body = { startedAt: 1798181706800, spentSeconds: 60, results: [result] }

test('listOf nhận cả mảng lẫn trang dữ liệu', () => {
  assert.deepEqual(listOf([{ a: 1 }]), [{ a: 1 }])
  assert.deepEqual(listOf({ listData: [{ a: 1 }] }), [{ a: 1 }])
  assert.deepEqual(listOf(null), [])
})

test('rewriteMedia đổi link ở mọi cấp, giữ nguyên link khác', () => {
  const input = { a: 'https://cdn.test/x.png', b: [{ c: 'https://cdn.test/y.mp3', d: 'https://other.test/z' }] }
  assert.deepEqual(rewriteMedia(input, 'https://cdn.test/'), { a: '/media/x.png', b: [{ c: '/media/y.mp3', d: 'https://other.test/z' }] })
})

test('toScoreRequest dùng hồ sơ của phiên và chuyển speechData thành chuỗi', () => {
  const r = toScoreRequest({ ...body, profileId: 999, results: [{ ...result, speechData: { type: 'speech' } }] }, 7)
  assert.equal(r?.profileId, 7)
  assert.equal(r?.details[0]?.speechData, '{"type":"speech"}')
})

test('toScoreRequest từ chối dữ liệu sai', () => {
  for (const bad of [null, {}, { ...body, results: [] }, { ...body, spentSeconds: -1 },
    { ...body, results: [{ ...result, score: 11 }] }, { ...body, results: [{ ...result, gameItemId: 'x' }] }]) {
    assert.equal(toScoreRequest(bad, 7), null)
  }
})
