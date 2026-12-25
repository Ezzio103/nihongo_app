import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import test from 'node:test'

const calls = []
let prefs = {}
const synth = {
  addEventListener() {},
  getVoices: () => [{ name: 'Kyoko', lang: 'ja-JP', localService: true }],
  speak: utterance => calls.push(utterance),
  cancel: () => calls.push('cancel')
}
globalThis.window = { speechSynthesis: synth, addEventListener() {}, SpeechSynthesisUtterance: class {
  constructor(text) { this.text = text }
} }
globalThis.SpeechSynthesisUtterance = window.SpeechSynthesisUtterance
globalThis.document = { addEventListener() {}, getElementById() {}, querySelector() {} }
Object.defineProperty(globalThis, 'localStorage', { value: { getItem: () => JSON.stringify(prefs) } })
const source = await readFile(new URL('../../app/javascript/pronunciation.js', import.meta.url))
const { reading, pronunciation } = await import('data:text/javascript;base64,' + source.toString('base64'))
const word = { word: '生物', phonetic: 'なまもの' }

test('prefer Japanese readings, fall back to the word for romaji or missing kana', () => {
  assert.equal(reading(word, true), 'なまもの')
  assert.equal(reading(word, false), '生物')
  assert.equal(reading({ ...word, phonetic: 'seibutsu' }, true), '生物')
  assert.equal(reading({ ...word, phonetic: 'ｾｲﾌﾞﾂ' }, true), 'セイブツ')
  assert.equal(reading({ word: '雪' }, true), '雪')
})

test('automatic triggers are independent and replay stops stale repetitions', () => {
  prefs = { answer: false, flip: false, repeats: 2, rate: 0.9 }
  pronunciation.play(word, 'answer')
  pronunciation.play(word, 'flip')
  assert.equal(calls.length, 0)
  pronunciation.play(word, 'timeout')
  const first = calls[0]
  assert.equal(first.text, 'なまもの')
  assert.equal(first.lang, 'ja-JP')
  assert.equal(first.rate, 0.9)
  pronunciation.play(word)
  assert.equal(calls[1], 'cancel')
  first.onend()
  assert.equal(calls.length, 3)
  calls[2].onend()
  calls[3].onend()
  assert.equal(calls.length, 4)
  assert.equal(pronunciation.busy, false)
  pronunciation.play(word)
  calls.at(-1).onerror({ error: 'not-allowed' })
  assert.equal(pronunciation.busy, false)
})
