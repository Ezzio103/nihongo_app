// Run with node --test test/javascript/study_progress.test.mjs
import test from 'node:test'
import { readFile } from 'node:fs/promises'
import assert from 'node:assert/strict'

const status = { dataset: { key: 'study:v1:1:1:quiz', back: '/word_lists/1' } }
const store = new Map()
globalThis.window = { addEventListener() {} }
globalThis.document = { addEventListener() {}, getElementById: () => status }
globalThis.history = { replaceState() {} }
globalThis.location = { search: '', pathname: '/word_lists/1/quiz' }
Object.defineProperty(globalThis, 'localStorage', { value: {
  getItem: key => store.get(key) ?? null,
  setItem: (key, value) => store.set(key, value),
  removeItem: key => store.delete(key)
} })

// Rails serves .js as modules, while the project's Node 20 treats .js as CommonJS.
const source = await readFile(new URL('../../app/javascript/study_progress.js', import.meta.url))
const { studyProgress } = await import('data:text/javascript;base64,' + source.toString('base64'))
const words = Array.from({ length: 305 }, (_, id) => ({ id }))

test.beforeEach(() => store.clear())

test('resume question 201 in the original range and order, then finish', () => {
  const order = words.slice(3, 303).reverse()
  const state = { correct: 180, total: 200, options: [102, 12, 91, 73], showWord: false }
  studyProgress(order).save(200, state)
  const resumed = studyProgress(words)
  assert.deepEqual(resumed.words, order)
  assert.equal(resumed.index, 200)
  assert.deepEqual(resumed.state, state)
  resumed.save(300)
  assert.equal(store.size, 0)
})

test('deletions before the current word do not skip the next question', () => {
  studyProgress(words).save(200, { correct: 175, total: 200 })
  const resumed = studyProgress(words.filter(w => w.id !== 10 && w.id !== 200))
  assert.equal(resumed.words[resumed.index].id, 201)
  assert.equal(resumed.state.correct, 175)
})

test('an older tab cannot overwrite later progress or revive a finished lesson', () => {
  const first = studyProgress(words)
  first.save(1)
  const second = studyProgress(words)
  second.save(2)
  assert.equal(first.save(1), false)
  assert.equal(studyProgress(words).index, 2)
  second.save(words.length)
  assert.equal(first.save(1), false)
  assert.equal(store.size, 0)
})
