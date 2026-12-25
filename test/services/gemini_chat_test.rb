# bundle exec ruby test/services/gemini_chat_test.rb
require "minitest/autorun"
require "active_support/all"
require_relative "../../app/services/ai_prompts"
require_relative "../../app/services/gemini_service"

class GeminiChatTest < Minitest::Test
  def test_keeps_both_roles_and_word_context
    messages = [
      { role: "user", content: "雪 là gì?" },
      { role: "assistant", content: "Tuyết" },
      { role: "user", content: "Ví dụ?" }
    ]
    payload = AiPrompts.chat_with_history(messages, "雪")
    assert_equal %w[user model user], payload[:contents].pluck(:role)
    assert_equal messages.pluck(:content), payload[:contents].map { |turn| turn.dig(:parts, 0, :text) }
    assert_includes payload.dig(:systemInstruction, :parts, 0, :text), "雪"
  end

  def test_discards_incomplete_pairs_before_latest_question
    messages = [
      { role: "user", content: "a" * AiPrompts::MAX_CHAT_CONTEXT_CHARS },
      { role: "assistant", content: "old reply" },
      { role: "user", content: "latest" }
    ]
    turns = AiPrompts.chat_with_history(messages)[:contents]
    assert_equal [ { role: "user", parts: [ { text: "latest" } ] } ], turns
  end
end
