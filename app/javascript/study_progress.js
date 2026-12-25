// Keep only word IDs, so edits to words and notes are reflected on resume.
function readProgress(key) {
  try {
    const saved = JSON.parse(localStorage.getItem(key))
    if (Array.isArray(saved?.ids) && saved.ids.every(Number.isSafeInteger) &&
        Number.isInteger(saved.index) && saved.index >= 0 && saved.index < saved.ids.length) {
      return saved
    }
  } catch {
    // Unavailable storage or invalid JSON should never block a lesson.
  }
  return null
}

function refreshLinks() {
  document.querySelectorAll('[data-resume-key]').forEach(link => {
    const saved = readProgress(link.dataset.resumeKey)
    link.hidden = !saved
    if (saved) link.textContent = `Tiếp tục ${link.dataset.label} · ${saved.index + 1}/${saved.ids.length}`
  })
}

for (const event of ['pageshow', 'storage']) window.addEventListener(event, refreshLinks)
for (const event of ['turbo:load', 'turbo:frame-load']) document.addEventListener(event, refreshLinks)

export function studyProgress(words) {
  const status = document.getElementById('studyStatus')
  const { key, back } = status.dataset
  const saved = readProgress(key)
  const fresh = new URLSearchParams(location.search).has('new_session')
  if (fresh && saved && !confirm('Bắt đầu lại sẽ thay thế bài đang làm dở. Bạn muốn bắt đầu lại?')) {
    location.replace(back)
    return null
  }

  // Reload and resume fetch the whole list, even if the initial range or stars changed.
  history.replaceState(history.state, '', location.pathname)
  let index = 0
  let state = {}
  if (saved && !fresh) {
    const byId = new Map(words.map(word => [word.id, word]))
    words = saved.ids.map(id => byId.get(id)).filter(Boolean)
    index = saved.ids.slice(0, saved.index).filter(id => byId.has(id)).length
    if (index >= words.length || (key.endsWith(':quiz') && words.length < 4)) {
      alert('Các từ còn lại đã bị xóa hoặc không đủ để tiếp tục bài này.')
      try { localStorage.removeItem(key) } catch {}
      location.replace(back)
      return null
    }
    if (saved.ids[saved.index] === words[index].id) state = saved.state || {}
    else state = { correct: saved.state?.correct, total: saved.state?.total }
  }

  let revision = saved?.revision
  function save(position, details = {}) {
    try {
      // A second tab may have advanced or completed this lesson.
      if (readProgress(key)?.revision !== revision) {
        status.textContent = 'Bài đã thay đổi ở tab khác. Hãy tải lại trang để tiếp tục.'
        return false
      }
      if (position >= words.length) {
        localStorage.removeItem(key)
        revision = undefined
      } else {
        const next = { ids: words.map(w => w.id), index: position, state: details, revision: crypto.randomUUID() }
        localStorage.setItem(key, JSON.stringify(next))
        revision = next.revision
      }
      return true
    } catch {
      status.textContent = 'Không lưu được tiến độ. Hãy kiểm tra bộ nhớ trình duyệt.'
      return false
    }
  }

  return {
    words, index, state, save, resumed: !!saved && !fresh,
    finish() {
      save(words.length)
      location.replace(back)
    }
  }
}
