// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails

// Configure Rails UJS / Turbo
import "@hotwired/turbo-rails"
import "bootstrap"

// ====== AI CHAT FUNCTIONS ======
let aiChatHistory = [];
let aiCurrentWord = null;
let aiCurrentPhonetic = null;
let aiCurrentMeaning = null;
let aiCurrentWordId = null;
let aiCurrentWordListId = null;

function openAiChat(word, phonetic, meaning, wordId, wordListId) {
  aiChatHistory = [];
  aiCurrentWord = word || null;
  aiCurrentPhonetic = phonetic || '';
  aiCurrentMeaning = meaning || '';
  aiCurrentWordId = wordId || null;
  aiCurrentWordListId = wordListId || null;

  const contextLabel = document.getElementById('aiChatContext');
  if (contextLabel) {
    contextLabel.textContent = word ? `- T\u1EEB: ${word}` : '- H\u1ECFi chung';
  }

  const messagesArea = document.getElementById('aiChatMessages');
  if (messagesArea) {
    messagesArea.innerHTML = '<div class="text-center text-muted py-4"><p>B\u1EAFt \u0111\u1EA7u h\u1ECFi Gemini v\u1EC1 t\u1EEB v\u1EF1ng ti\u1EBFng Nh\u1EADt!</p><small>Ch\u1ECDn h\u00E0nh \u0111\u1ED9ng nhanh \u1EDF tr\u00EAn ho\u1EB7c nh\u1EADp c\u00E2u h\u1ECFi b\u00EAn d\u01B0\u1EDBi.</small></div>';
  }

  document.getElementById('aiChatWordId').value = wordId || '';
  document.getElementById('aiChatWordText').value = word || '';
  document.getElementById('aiChatWordListId').value = wordListId || '';

  updateSaveButton();
}

function openAiChatGeneral() {
  openAiChat(null, '', '', null, null);
}

async function sendAiMessage(message) {
  if (!message || message.trim() === '') return;

  const messagesArea = document.getElementById('aiChatMessages');
  // Clear initial placeholder
  if (messagesArea.querySelector('.text-center.text-muted')) {
    messagesArea.innerHTML = '';
  }

  // Add user message
  appendUserMessage(message);
  aiChatHistory.push({ role: 'user', content: message });

  // Show loading
  appendLoading();

  const csrfToken = document.querySelector('meta[name="csrf-token"]').content;

  const maxRetries = 5; // Maximum retry attempts
  let retryCount = 0;
  let lastError = null;

  while (retryCount <= maxRetries) {
    try {
      const response = await fetch('/ai/chat', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': csrfToken,
          'Accept': 'application/json'
        },
        body: JSON.stringify({
          messages: aiChatHistory,
          context_word: aiCurrentWord,
          message: message
        })
      });

      const data = await response.json();

      if (data.success && data.response) {
        removeLoading();
        appendAiMessage(data.response);
        aiChatHistory.push({ role: 'assistant', content: data.response });
        return;
      } else if (data.rate_limited && retryCount < maxRetries) {
        // Rate limit error - retry with exponential backoff
        retryCount++;
        const retryDelay = Math.min(2 ** retryCount, 30); // 2s, 4s, 8s, 16s, 30s
        updateLoadingMessage(`Rate limit, đang thử lại (${retryCount}/${maxRetries}) sau ${retryDelay}s...`);
        await new Promise(resolve => setTimeout(resolve, retryDelay * 1000));
        lastError = data.error;
      } else {
        // Other error or max retries reached
        removeLoading();
        if (data.rate_limited) {
          appendAiMessage(`Vẫn bị rate limit sau ${maxRetries} lần thử. Vui lòng thử lại sau.`);
        } else {
          appendAiMessage(data.error || 'Có lỗi xảy ra. Vui lòng thử lại.');
        }
        return;
      }
    } catch (error) {
      if (retryCount < maxRetries) {
        // Network error - retry with exponential backoff
        retryCount++;
        const retryDelay = Math.min(2 ** retryCount, 30);
        updateLoadingMessage(`Lỗi kết nối, đang thử lại (${retryCount}/${maxRetries}) sau ${retryDelay}s...`);
        await new Promise(resolve => setTimeout(resolve, retryDelay * 1000));
        lastError = error.message;
      } else {
        removeLoading();
        appendAiMessage('Lỗi kết nối sau ' + maxRetries + ' lần thử. Vui lòng thử lại.');
        return;
      }
    }
  }

  // If we get here, all retries failed
  removeLoading();
  appendAiMessage(lastError || 'Đã thử ' + maxRetries + ' lần nhưng vẫn lỗi. Vui lòng thử lại sau.');
}

async function quickAiAction(actionType) {
  let message = '';
  const word = aiCurrentWord || '';
  const meaning = aiCurrentMeaning || '';

  switch (actionType) {
    case 'explain':
      message = `Gi\u1EA3i th\u00EDch t\u1EEB\u300C${word}\u300D${meaning ? '(' + meaning + ')' : ''}`;
      // Use dedicated endpoint
      await callAiEndpoint('/ai/explain', { word: word, phonetic: aiCurrentPhonetic, meaning: meaning });
      return;
    case 'example':
      message = `Cho v\u00ED d\u1EE5 v\u1EDBi t\u1EEB\u300C${word}\u300D`;
      await callAiEndpoint('/ai/examples', { word: word, phonetic: aiCurrentPhonetic, meaning: meaning });
      return;
    case 'sample_note':
      message = `L\u1EA5y note m\u1EABu cho t\u1EEB\u300C${word}\u300D`;
      await callAiEndpoint('/ai/template_note', { word: word, phonetic: aiCurrentPhonetic, meaning: meaning });
      return;
    case 'practice':
      message = `Cho c\u00E2u luy\u1EC7n d\u1ECBch v\u1EDBi t\u1EEB\u300C${word}\u300D`;
      await callAiEndpoint('/ai/translation_sentence', { word: word, phonetic: aiCurrentPhonetic, meaning: meaning });
      return;
    case 'free':
      document.getElementById('aiChatInput').focus();
      return;
    default:
      message = actionType;
  }

  sendAiMessage(message);
}

async function callAiEndpoint(url, params) {
  const messagesArea = document.getElementById('aiChatMessages');
  if (messagesArea.querySelector('.text-center.text-muted')) {
    messagesArea.innerHTML = '';
  }

  const displayMessage = Object.entries(params).filter(([k,v]) => v).map(([k,v]) => `${k}: ${v}`).join(', ');
  appendUserMessage(displayMessage);
  appendLoading();

  const csrfToken = document.querySelector('meta[name="csrf-token"]').content;

  const maxRetries = 5; // Maximum retry attempts
  let retryCount = 0;
  let lastError = null;

  while (retryCount <= maxRetries) {
    try {
      const response = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': csrfToken,
          'Accept': 'application/json'
        },
        body: JSON.stringify(params)
      });

      const data = await response.json();

      if (data.success && data.response) {
        removeLoading();
        appendAiMessage(data.response);
        aiChatHistory.push({ role: 'user', content: displayMessage });
        aiChatHistory.push({ role: 'assistant', content: data.response });
        return;
      } else if (data.rate_limited && retryCount < maxRetries) {
        // Rate limit error - retry with exponential backoff
        retryCount++;
        const retryDelay = Math.min(2 ** retryCount, 30); // 2s, 4s, 8s, 16s, 30s
        updateLoadingMessage(`Rate limit, đang thử lại (${retryCount}/${maxRetries}) sau ${retryDelay}s...`);
        await new Promise(resolve => setTimeout(resolve, retryDelay * 1000));
        lastError = data.error;
      } else {
        // Other error or max retries reached
        removeLoading();
        if (data.rate_limited) {
          appendAiMessage(`Vẫn bị rate limit sau ${maxRetries} lần thử. Vui lòng thử lại sau.`);
        } else {
          appendAiMessage(data.error || 'Có lỗi xảy ra.');
        }
        return;
      }
    } catch (error) {
      if (retryCount < maxRetries) {
        // Network error - retry with exponential backoff
        retryCount++;
        const retryDelay = Math.min(2 ** retryCount, 30);
        updateLoadingMessage(`Lỗi kết nối, đang thử lại (${retryCount}/${maxRetries}) sau ${retryDelay}s...`);
        await new Promise(resolve => setTimeout(resolve, retryDelay * 1000));
        lastError = error.message;
      } else {
        removeLoading();
        appendAiMessage('Lỗi kết nối sau ' + maxRetries + ' lần thử. Vui lòng thử lại.');
        return;
      }
    }
  }

  // If we get here, all retries failed
  removeLoading();
  appendAiMessage(lastError || 'Đã thử ' + maxRetries + ' lần nhưng vẫn lỗi. Vui lòng thử lại sau.');
}

function appendUserMessage(text) {
  const messagesArea = document.getElementById('aiChatMessages');
  const div = document.createElement('div');
  div.className = 'd-flex justify-content-end mb-3';
  div.innerHTML = `<div class="bg-primary text-white rounded-3 py-2 px-3" style="max-width: 80%;"><div class="message-content">${escapeHtml(text)}</div></div>`;
  messagesArea.appendChild(div);
  messagesArea.scrollTop = messagesArea.scrollHeight;
}

function appendAiMessage(text) {
  const messagesArea = document.getElementById('aiChatMessages');
  const div = document.createElement('div');
  div.className = 'd-flex justify-content-start mb-3 ai-response-message';
  div.innerHTML = `
    <div class="bg-light border rounded-3 py-2 px-3" style="max-width: 80%;">
      <div class="form-check mb-1">
        <input class="form-check-input ai-message-checkbox" type="checkbox" onchange="updateSaveButton()">
        <label class="form-check-label small text-muted">Ch\u1ECDn \u0111\u1EC3 l\u01B0u</label>
      </div>
      <div class="message-content" style="white-space: pre-wrap;">${escapeHtml(text)}</div>
    </div>`;
  messagesArea.appendChild(div);
  messagesArea.scrollTop = messagesArea.scrollHeight;
}

function appendLoading() {
  const messagesArea = document.getElementById('aiChatMessages');
  const div = document.createElement('div');
  div.id = 'aiLoadingIndicator';
  div.className = 'd-flex justify-content-start mb-3';
  div.innerHTML = '<div class="bg-light border rounded-3 py-2 px-3"><div class="spinner-border spinner-border-sm text-primary me-2" role="status"></div>\u0110ang suy ngh\u0129...</div>';
  messagesArea.appendChild(div);
  messagesArea.scrollTop = messagesArea.scrollHeight;
}

function updateLoadingMessage(message) {
  const el = document.getElementById('aiLoadingIndicator');
  if (el) {
    el.innerHTML = `<div class="bg-light border rounded-3 py-2 px-3"><div class="spinner-border spinner-border-sm text-primary me-2" role="status"></div>${escapeHtml(message)}</div>`;
    const messagesArea = document.getElementById('aiChatMessages');
    if (messagesArea) {
      messagesArea.scrollTop = messagesArea.scrollHeight;
    }
  }
}

function removeLoading() {
  const el = document.getElementById('aiLoadingIndicator');
  if (el) el.remove();
}

function updateSaveButton() {
  const checkboxes = document.querySelectorAll('.ai-message-checkbox:checked');
  const saveBtn = document.querySelector('[data-ai-save-btn]') || document.querySelector('.btn-success[onclick*="saveAiToNote"]');
  // Enable/disable based on checkboxes
  const saveBtnEl = document.getElementById('aiSaveBtn');
  if (saveBtnEl) {
    saveBtnEl.disabled = checkboxes.length === 0;
  }
}

async function saveAiToNote() {
  const checkboxes = document.querySelectorAll('.ai-message-checkbox:checked');
  if (checkboxes.length === 0) return;

  let selectedTexts = [];
  checkboxes.forEach(cb => {
    const messageDiv = cb.closest('.ai-response-message');
    if (messageDiv) {
      const content = messageDiv.querySelector('.message-content');
      if (content) selectedTexts.push(content.textContent);
    }
  });

  const textToSave = selectedTexts.join('\n\n---\n\n');
  const wordId = document.getElementById('aiChatWordId').value;
  const wordListId = document.getElementById('aiChatWordListId').value;
  const csrfToken = document.querySelector('meta[name="csrf-token"]').content;

  if (wordId && wordListId) {
    // Save to word note (append)
    try {
      // First get current note
      const getResponse = await fetch(`/word_lists/${wordListId}/words/${wordId}.json`, {
        headers: { 'Accept': 'application/json' }
      });
      const wordData = await getResponse.json();
      const currentNote = wordData.note || '';
      const newNote = currentNote ? currentNote + '\n\n---\n\n' + textToSave : textToSave;

      const response = await fetch(`/word_lists/${wordListId}/words/${wordId}/update_note`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': csrfToken,
          'Accept': 'application/json'
        },
        body: JSON.stringify({ note: newNote })
      });

      const data = await response.json();
      if (data.success) {
        markSavedMessages(checkboxes);
      } else {
        alert('L\u1ED7i khi l\u01B0u: ' + (data.errors || []).join(', '));
      }
    } catch (error) {
      alert('L\u1ED7i k\u1EBFt n\u1ED1i khi l\u01B0u.');
    }
  } else {
    // Save to general note
    try {
      const response = await fetch('/general_note', {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': csrfToken,
          'Accept': 'application/json'
        },
        body: JSON.stringify({ general_note: textToSave, append: true })
      });

      const data = await response.json();
      if (data.success) {
        markSavedMessages(checkboxes);
      } else {
        alert('L\u1ED7i khi l\u01B0u.');
      }
    } catch (error) {
      alert('L\u1ED7i k\u1EBFt n\u1ED1i khi l\u01B0u.');
    }
  }
}

function escapeHtml(text) {
  const div = document.createElement('div');
  div.textContent = text;
  return div.innerHTML;
}

// Mark saved messages: uncheck checkbox and show checkmark
function markSavedMessages(checkboxes) {
  checkboxes.forEach(cb => {
    cb.checked = false;
    cb.disabled = true;
    const label = cb.nextElementSibling;
    if (label) {
      label.textContent = '\u2713 \u0110\u00E3 l\u01B0u';
      label.classList.remove('text-muted');
      label.classList.add('text-success', 'fw-semibold');
    }
  });
  updateSaveButton();
}

// Custom AI prompt action
async function customAiAction(promptId) {
  const word = aiCurrentWord || '';
  const phonetic = aiCurrentPhonetic || '';
  const meaning = aiCurrentMeaning || '';

  await callAiEndpoint('/ai/custom_prompt', {
    custom_prompt_id: promptId,
    word: word,
    phonetic: phonetic,
    meaning: meaning
  });
}

// Close modal then navigate (avoid aria-hidden focus trap)
function closeModalAndNavigate(url) {
  const modalEl = document.getElementById('aiChatModal');
  if (modalEl) {
    const modal = bootstrap.Modal.getInstance(modalEl);
    if (modal) {
      modalEl.addEventListener('hidden.bs.modal', () => {
        window.location.href = url;
      }, { once: true });
      modal.hide();
      return;
    }
  }
  window.location.href = url;
}

// ====== NOTE EDITOR IN AI POPUP ======
async function openNoteEditor() {
  const editorArea = document.getElementById('aiNoteEditorArea');
  const editorText = document.getElementById('aiNoteEditorText');
  const editorTitle = document.getElementById('aiNoteEditorTitle');
  if (!editorArea || !editorText) return;

  const wordId = document.getElementById('aiChatWordId').value;
  const wordListId = document.getElementById('aiChatWordListId').value;

  if (wordId && wordListId) {
    editorTitle.textContent = 'Sửa ghi chú từ: ' + (aiCurrentWord || '');
    try {
      const resp = await fetch(`/word_lists/${wordListId}/words/${wordId}.json`, { headers: { 'Accept': 'application/json' } });
      const data = await resp.json();
      editorText.value = data.note || '';
    } catch (e) {
      editorText.value = '';
    }
  } else {
    editorTitle.textContent = 'Sửa ghi chú chung';
    try {
      const resp = await fetch('/general_note.json', { headers: { 'Accept': 'application/json' } });
      const data = await resp.json();
      editorText.value = data.general_note || '';
    } catch (e) {
      editorText.value = '';
    }
  }

  editorArea.classList.remove('d-none');
}

async function saveNoteFromEditor() {
  const editorText = document.getElementById('aiNoteEditorText');
  if (!editorText) return;

  const wordId = document.getElementById('aiChatWordId').value;
  const wordListId = document.getElementById('aiChatWordListId').value;
  const csrfToken = document.querySelector('meta[name="csrf-token"]').content;

  try {
    let response;
    if (wordId && wordListId) {
      response = await fetch(`/word_lists/${wordListId}/words/${wordId}/update_note`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': csrfToken, 'Accept': 'application/json' },
        body: JSON.stringify({ note: editorText.value })
      });
    } else {
      response = await fetch('/general_note', {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': csrfToken, 'Accept': 'application/json' },
        body: JSON.stringify({ general_note: editorText.value })
      });
    }

    const data = await response.json();
    if (data.success) {
      closeNoteEditor();
      const saveBtn = document.getElementById('aiEditNoteBtn');
      if (saveBtn) {
        saveBtn.textContent = '✓ Đã lưu note';
        saveBtn.classList.add('btn-success');
        saveBtn.classList.remove('btn-outline-primary');
        setTimeout(() => {
          saveBtn.textContent = '✏ Sửa Note';
          saveBtn.classList.remove('btn-success');
          saveBtn.classList.add('btn-outline-primary');
        }, 2000);
      }
    } else {
      alert('Lỗi khi lưu: ' + ((data.errors || []).join(', ') || 'Unknown error'));
    }
  } catch (e) {
    alert('Lỗi kết nối khi lưu note.');
  }
}

function closeNoteEditor() {
  const editorArea = document.getElementById('aiNoteEditorArea');
  if (editorArea) editorArea.classList.add('d-none');
}

// ====== GENERAL NOTE TOGGLE (dashboard) ======
function toggleGeneralNote() {
  const editDiv = document.getElementById('generalNoteEdit');
  const displayDiv = document.getElementById('generalNoteDisplay');
  if (editDiv) editDiv.classList.toggle('d-none');
  if (displayDiv) displayDiv.classList.toggle('d-none');
}

// ====== STAR RATING ======
async function updateStar(wordListId, wordId, star) {
  const csrfToken = document.querySelector('meta[name="csrf-token"]').content;

  try {
    const response = await fetch(`/word_lists/${wordListId}/words/${wordId}/update_star`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        'X-CSRF-Token': csrfToken,
        'Accept': 'application/json'
      },
      body: JSON.stringify({ star: star })
    });

    const data = await response.json();
    if (data.success) {
      // Update star display
      const ratingSpan = document.querySelector(`[data-word-id="${wordId}"] .star-rating, #word_${wordId} .star-rating`);
      if (ratingSpan) {
        const stars = ratingSpan.querySelectorAll('.star');
        stars.forEach((s, i) => {
          if (i < star) {
            s.className = 'star active';
            s.textContent = '\u2605';
          } else {
            s.className = 'star inactive';
            s.textContent = '\u2606';
          }
        });
      }
    }
  } catch (error) {
    console.error('Error updating star:', error);
  }
}

// ====== FLASHCARD ======
let flashcardIndex = 0;
let flashcardWords = [];

function getCurrentFlashcardWord() {
  return flashcardWords[flashcardIndex] || null;
}

function initFlashcards(words) {
  flashcardWords = words;
  flashcardIndex = 0;
  showFlashcard();
}

function showFlashcard() {
  if (flashcardWords.length === 0) return;

  const word = flashcardWords[flashcardIndex];
  document.getElementById('fcWord').textContent = word.word;
  document.getElementById('fcPhonetic').textContent = word.phonetic || '';
  document.getElementById('fcMeaning').textContent = word.meaning || '';

  const noteEl = document.getElementById('fcNote');
  if (noteEl) {
    const noteText = word.note || '';
    noteEl.textContent = noteText.length > 200 ? noteText.substring(0, 200) + '...' : noteText;
  }

  const noteTextarea = document.getElementById('fcNoteEdit');
  if (noteTextarea) noteTextarea.value = word.note || '';

  document.getElementById('fcCounter').textContent = `${flashcardIndex + 1} / ${flashcardWords.length}`;

  // Update star display
  const starContainer = document.getElementById('fcStars');
  if (starContainer) {
    starContainer.innerHTML = '';
    for (let i = 1; i <= 4; i++) {
      const span = document.createElement('span');
      span.className = `star ${i <= word.star ? 'active' : 'inactive'}`;
      span.textContent = i <= word.star ? '\u2605' : '\u2606';
      span.role = 'button';
      span.onclick = () => updateFlashcardStar(i);
      starContainer.appendChild(span);
    }
  }

  // Reset flip
  const card = document.getElementById('flashcard');
  if (card) card.classList.remove('flipped');
}

function flipCard() {
  const card = document.getElementById('flashcard');
  if (card) card.classList.toggle('flipped');
}

function nextCard() {
  if (flashcardIndex < flashcardWords.length - 1) {
    flashcardIndex++;
    showFlashcard();
  }
}

function prevCard() {
  if (flashcardIndex > 0) {
    flashcardIndex--;
    showFlashcard();
  }
}

async function updateFlashcardStar(star) {
  const word = flashcardWords[flashcardIndex];
  if (!word) return;
  await updateStar(word.word_list_id, word.id, star);
  word.star = star;
  showFlashcard();
}

async function saveFlashcardNote() {
  const word = flashcardWords[flashcardIndex];
  if (!word) return;

  const noteTextarea = document.getElementById('fcNoteEdit');
  const newNote = noteTextarea.value;
  const csrfToken = document.querySelector('meta[name="csrf-token"]').content;

  try {
    const response = await fetch(`/word_lists/${word.word_list_id}/words/${word.id}/update_note`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        'X-CSRF-Token': csrfToken,
        'Accept': 'application/json'
      },
      body: JSON.stringify({ note: newNote })
    });

    const data = await response.json();
    if (data.success) {
      word.note = newNote;
      showFlashcard();
      alert('\u0110\u00E3 l\u01B0u ghi ch\u00FA!');
    }
  } catch (error) {
    alert('L\u1ED7i khi l\u01B0u ghi ch\u00FA.');
  }
}

// ====== QUIZ ======
window.quizCorrectId = null;

function checkQuizAnswer(selectedId, btnElement) {
  const buttons = document.querySelectorAll('.quiz-option');
  buttons.forEach(btn => {
    btn.disabled = true;
    const id = parseInt(btn.dataset.optionId);
    if (id === window.quizCorrectId) {
      btn.classList.remove('btn-outline-primary');
      btn.classList.add('btn-success');
    } else if (id === selectedId && id !== window.quizCorrectId) {
      btn.classList.remove('btn-outline-primary');
      btn.classList.add('btn-danger');
    }
  });

  const resultDiv = document.getElementById('quizResult');
  const correctButton = Array.from(buttons).find((btn) => parseInt(btn.dataset.optionId) === window.quizCorrectId);
  const correctText = correctButton ? escapeHtml(correctButton.textContent.trim()) : '';
  if (resultDiv) {
    if (selectedId === window.quizCorrectId) {
      resultDiv.innerHTML = `<div class="alert alert-success">Ch\u00EDnh x\u00E1c!<br><small>\u0110\u00E1p \u00E1n \u0111\u00FAng: <strong>${correctText}</strong></small></div>`;
    } else {
      resultDiv.innerHTML = `<div class="alert alert-danger">Sai r\u1ED3i!<br><small>\u0110\u00E1p \u00E1n \u0111\u00FAng: <strong>${correctText}</strong></small></div>`;
    }
    resultDiv.classList.remove('d-none');
  }

  const nextBtn = document.getElementById('quizNextBtn');
  if (nextBtn) nextBtn.classList.remove('d-none');
}

// ====== TRANSLATION PRACTICE ======
async function submitTranslation() {
  const userTranslation = document.getElementById('translationInput').value.trim();
  if (!userTranslation) return;

  const word = document.getElementById('practiceWord').dataset.word;
  const meaning = document.getElementById('practiceWord').dataset.meaning;
  const sentence = document.getElementById('practiceSentence').textContent;

  const csrfToken = document.querySelector('meta[name="csrf-token"]').content;
  const resultDiv = document.getElementById('translationResult');
  resultDiv.innerHTML = '<div class="spinner-border spinner-border-sm text-primary me-2"></div>\u0110ang \u0111\u00E1nh gi\u00E1...';
  resultDiv.classList.remove('d-none');

  try {
    const response = await fetch('/ai/evaluate_translation', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-CSRF-Token': csrfToken,
        'Accept': 'application/json'
      },
      body: JSON.stringify({
        word: word,
        vietnamese_sentence: sentence,
        user_translation: userTranslation,
        meaning: meaning
      })
    });

    const data = await response.json();
    if (data.success && data.response) {
      resultDiv.innerHTML = `<div class="card border-success"><div class="card-body"><pre style="white-space: pre-wrap; font-family: inherit;">${escapeHtml(data.response)}</pre><button class="btn btn-sm btn-outline-success mt-2" onclick="saveTranslationResult()">L\u01B0u v\u00E0o Note</button></div></div>`;
    } else {
      resultDiv.innerHTML = `<div class="alert alert-danger">${data.error || 'C\u00F3 l\u1ED7i x\u1EA3y ra.'}</div>`;
    }
  } catch (error) {
    resultDiv.innerHTML = '<div class="alert alert-danger">L\u1ED7i k\u1EBFt n\u1ED1i.</div>';
  }
}

// ====== EVENT LISTENERS ======
// Dùng turbo:load thay DOMContentLoaded vì Turbo thay thế body khi navigate
// turbo:load fire cả lần đầu VÀ mỗi lần Turbo navigation
document.addEventListener('turbo:load', () => {
  // AI Chat send button
  const aiInput = document.getElementById('aiChatInput');
  if (aiInput && !aiInput.dataset.boundEnter) {
    aiInput.dataset.boundEnter = '1';
    // Prevent sending during IME composition (Vietnamese/Japanese input)
    let isComposing = false;
    aiInput.addEventListener('compositionstart', () => { isComposing = true; });
    aiInput.addEventListener('compositionend', () => { isComposing = false; });
    aiInput.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' && !e.shiftKey && !isComposing && !e.isComposing) {
        e.preventDefault();
        const message = aiInput.value.trim();
        if (message) {
          sendAiMessage(message);
          aiInput.value = '';
          aiInput.style.height = 'auto';
        }
      }
      // Shift+Enter: let default behavior insert newline (textarea)
    });
    // Auto-resize textarea as user types
    aiInput.addEventListener('input', () => {
      aiInput.style.height = 'auto';
      aiInput.style.height = Math.min(aiInput.scrollHeight, 120) + 'px';
    });
  }

  // AI Chat Send button click
  const sendBtn = document.getElementById('aiChatSendBtn');
  if (sendBtn && !sendBtn.dataset.boundSend) {
    sendBtn.dataset.boundSend = '1';
    sendBtn.addEventListener('click', () => {
      const aiIn = document.getElementById('aiChatInput');
      if (!aiIn) return;
      const message = aiIn.value.trim();
      if (message) {
        sendAiMessage(message);
        aiIn.value = '';
        aiIn.style.height = 'auto';
      }
    });
  }

  // General note toggle is now handled by inline onclick -> toggleGeneralNote()
});

// Make functions globally accessible
window.openAiChat = openAiChat;
window.openAiChatGeneral = openAiChatGeneral;
window.sendAiMessage = sendAiMessage;
window.quickAiAction = quickAiAction;
window.saveAiToNote = saveAiToNote;
window.updateStar = updateStar;
window.initFlashcards = initFlashcards;
window.getCurrentFlashcardWord = getCurrentFlashcardWord;
window.flipCard = flipCard;
window.nextCard = nextCard;
window.prevCard = prevCard;
window.saveFlashcardNote = saveFlashcardNote;
window.checkQuizAnswer = checkQuizAnswer;
window.submitTranslation = submitTranslation;
window.updateSaveButton = updateSaveButton;
window.openGeminiChat = openAiChat;
window.customAiAction = customAiAction;
window.closeModalAndNavigate = closeModalAndNavigate;
window.openNoteEditor = openNoteEditor;
window.saveNoteFromEditor = saveNoteFromEditor;
window.closeNoteEditor = closeNoteEditor;
window.toggleGeneralNote = toggleGeneralNote;

// Signal that all functions are ready
window.dispatchEvent(new Event('nihongo:ready'));
window._nihongoReady = true;
