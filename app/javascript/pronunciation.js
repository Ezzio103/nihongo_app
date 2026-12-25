const defaults = { answer: true, timeout: true, flip: true, kana: true, rate: 1, repeats: 1, voice: '' }
const synth = window.speechSynthesis
let active
let watchdog

function settingsKey() {
  const user = document.querySelector('[data-speech-user]')?.dataset.speechUser
  return `nihongo:speech:${user}`
}

function settings() {
  try {
    return { ...defaults, ...JSON.parse(localStorage.getItem(settingsKey())) }
  } catch {
    return defaults
  }
}

export function reading(word, preferKana) {
  const kana = word?.phonetic?.normalize('NFKC').trim() || ''
  const isKana = /^[\p{Script=Hiragana}\p{Script=Katakana}ー・\s]+$/u.test(kana) &&
    /[\p{Script=Hiragana}\p{Script=Katakana}]/u.test(kana)
  return preferKana && isKana ? kana : word?.word?.trim()
}

function status(text) {
  const el = document.getElementById('speechStatus')
  if (el) el.textContent = text
}

function japaneseVoices() {
  return synth?.getVoices().filter(voice => /^ja([-_]|$)/i.test(voice.lang)) || []
}

function stop() {
  clearTimeout(watchdog)
  if (active) {
    active = null
    synth.cancel()
  }
  status('')
}

function play(word, trigger = 'manual') {
  stop()
  const prefs = settings()
  if (trigger !== 'manual' && !prefs[trigger]) return
  const text = reading(word, prefs.kana)
  if (!text || document.hidden) return
  if (!synth || !window.SpeechSynthesisUtterance) return status('Trình duyệt này không hỗ trợ đọc tự động.')

  const voices = japaneseVoices()
  if (!voices.length && synth.getVoices().length) {
    return status('Không tìm thấy giọng tiếng Nhật. Hãy cài giọng tiếng Nhật trên thiết bị rồi thử lại.')
  }
  const voice = voices.find(v => v.voiceURI === prefs.voice) ||
    voices.find(v => v.localService && v.name === 'Kyoko') || voices.find(v => v.localService) || voices[0]
  let remaining = [1, 2, 3].includes(prefs.repeats) ? prefs.repeats : 1

  function speak() {
    const utterance = new SpeechSynthesisUtterance(text)
    utterance.lang = 'ja-JP'
    if (voice) utterance.voice = voice
    utterance.rate = [0.75, 0.9, 1, 1.25].includes(prefs.rate) ? prefs.rate : 1
    active = utterance
    utterance.onend = () => {
      if (active !== utterance) return
      clearTimeout(watchdog)
      active = null
      if (--remaining > 0) speak()
      else status('')
    }
    utterance.onerror = event => {
      if (active !== utterance) return
      stop()
      status(event.error === 'not-allowed' ? 'Bấm nút nghe để cho phép phát âm.' : 'Không đọc được. Hãy thử giọng khác trong Cài đặt.')
    }
    // Some engines never fire end/error when autoplay is blocked.
    watchdog = setTimeout(() => {
      stop()
      status('Giọng đọc không phản hồi. Bấm nút nghe để thử lại.')
    }, 12000)
    status('Đang đọc…')
    try {
      synth.speak(utterance)
    } catch {
      utterance.onerror({})
    }
  }
  speak()
}

export const pronunciation = { play, stop, get busy() { return !!active } }

function refreshVoices() {
  const select = document.getElementById('speechVoice')
  if (!select) return
  const voices = japaneseVoices()
  select.replaceChildren(new Option('Tự chọn giọng tiếng Nhật', ''))
  for (const voice of voices) select.add(new Option(voice.name, voice.voiceURI))
  select.value = settings().voice
  if (select.selectedIndex < 0) select.selectedIndex = 0
}

document.addEventListener('turbo:load', () => {
  if (!document.querySelector('[data-speech-user]')) return
  japaneseVoices() // Start loading voices before the first answer.
  const prefs = settings()
  document.querySelectorAll('[data-speech-pref]').forEach(input => {
    const value = prefs[input.dataset.speechPref]
    if (input.type === 'checkbox') input.checked = value
    else input.value = value
  })
  refreshVoices()
})

document.addEventListener('change', event => {
  const input = event.target
  const key = input.dataset.speechPref
  if (!key) return
  stop()
  const value = input.type === 'checkbox' ? input.checked : key === 'voice' ? input.value : Number(input.value)
  try {
    localStorage.setItem(settingsKey(), JSON.stringify({ ...settings(), [key]: value }))
  } catch {
    status('Không lưu được cài đặt. Hãy kiểm tra bộ nhớ trình duyệt.')
  }
})

synth?.addEventListener('voiceschanged', refreshVoices)
document.addEventListener('turbo:before-render', stop)
document.addEventListener('visibilitychange', () => { if (document.hidden) stop() })
window.addEventListener('pagehide', stop)
