# Tất cả prompts cho AI - tách riêng để dễ chỉnh sửa
module AiPrompts
  MAX_CHAT_MESSAGES = 20
  MAX_CHAT_CONTEXT_CHARS = 12_000

  # Rule chung cho tất cả prompt
  SYSTEM_RULE = <<~PROMPT
    Bạn là trợ lý học tiếng Nhật. Quy tắc trả lời:
    - Trả lời ngắn gọn, đúng trọng tâm, vào thẳng vấn đề
    - Không nói dài dòng, không giải thích thừa
    - Dùng tiếng Việt làm ngôn ngữ chính khi giải thích
    - Khi cho ví dụ tiếng Nhật, luôn kèm phiên âm và nghĩa tiếng Việt
    - Format rõ ràng, dễ đọc
  PROMPT

  # Prompt giải thích từ
  def self.explain_word(word, phonetic = "", meaning = "")
    <<~PROMPT
      #{SYSTEM_RULE}

      Giải thích từ tiếng Nhật sau:
      - Từ: #{word}
      #{"- Phiên âm: #{phonetic}" if phonetic.present?}
      #{"- Nghĩa đã biết: #{meaning}" if meaning.present?}

      Yêu cầu:
      1. Nghĩa chính (1-3 nghĩa thường dùng nhất)
      2. Cách dùng ngắn gọn
      3. Một câu ví dụ (tiếng Nhật + phiên âm + nghĩa tiếng Việt)
      4. Lưu ý quan trọng (nếu có, ví dụ: dễ nhầm với từ nào, sắc thái đặc biệt)
    PROMPT
  end

  # Prompt cho ví dụ
  def self.get_examples(word, phonetic = "", meaning = "")
    <<~PROMPT
      #{SYSTEM_RULE}

      Cho 3 câu ví dụ sử dụng từ「#{word}」#{"(#{meaning})" if meaning.present?}

      Format mỗi câu:
      🇯🇵 [Câu tiếng Nhật]
      📖 [Phiên âm romaji]
      🇻🇳 [Nghĩa tiếng Việt]
      🇬🇧 [Nghĩa tiếng Anh]
    PROMPT
  end

  # Prompt lấy note mẫu theo template
  def self.template_note(word, phonetic = "", meaning = "")
    <<~PROMPT
      #{SYSTEM_RULE}

      Tạo ghi chú học tập cho từ tiếng Nhật「#{word}」#{"(#{phonetic})" if phonetic.present?}

      Format CHÍNH XÁC như sau:
      📝 NGHĨA: [1-3 nghĩa thường dùng, ngăn cách bằng dấu ;]
      🏯 ÂM HÁN VIỆT: [Âm Hán Việt của các kanji trong từ, nếu có]
      🇬🇧 TIẾNG ANH: [Từ tiếng Anh tương ứng]

      📌 CÂU MẪU:
      🇻🇳 [Câu tiếng Việt]
      🇯🇵 [Câu tiếng Nhật]
      📖 [Phiên âm romaji]
      🇬🇧 [Câu tiếng Anh]
    PROMPT
  end

  # Prompt tạo câu luyện dịch
  def self.generate_translation(word, phonetic = "", meaning = "")
    <<~PROMPT
      #{SYSTEM_RULE}

      Tạo MỘT câu tiếng Việt đơn giản sử dụng nghĩa của từ「#{word}」#{"(#{meaning})" if meaning.present?}
      Câu phải tự nhiên, phù hợp giao tiếp hàng ngày, độ khó N3-N2.
      CHỈ cho câu tiếng Việt, KHÔNG cho đáp án.
    PROMPT
  end

  # Prompt chấm bài dịch
  def self.evaluate_translation(word, vietnamese_sentence, user_translation, meaning = "")
    <<~PROMPT
      #{SYSTEM_RULE}

      Từ đang học:「#{word}」#{"(#{meaning})" if meaning.present?}
      Câu gốc tiếng Việt: #{vietnamese_sentence}
      Bản dịch của người học: #{user_translation}

      Yêu cầu:
      1. Nhận xét bản dịch: đúng/sai/thiếu gì
      2. Dựa vào cách dịch của người học, hoàn thiện câu theo hướng họ đang dịch (nếu có thể)
      3. Cho câu dịch mẫu phù hợp nhất

      Format:
      📊 NHẬN XÉT: [đúng/sai/gần đúng + giải thích ngắn]
      ✏️ HOÀN THIỆN THEO CÁCH BẠN DỊCH: [câu hoàn chỉnh theo hướng dịch của người học, nếu có thể]
      ✅ CÂU MẪU: [câu dịch chuẩn]
      📖 PHIÊN ÂM: [romaji]
    PROMPT
  end

  # Prompt hỏi tự do
  def self.free_question(question, context_word = nil)
    context = if context_word
                "Ngữ cảnh: đang học từ「#{context_word}」. "
              else
                ""
              end

    <<~PROMPT
      #{SYSTEM_RULE}

      #{context}#{question}
    PROMPT
  end

  # Prompt chat với ngữ cảnh (gửi kèm lịch sử)
  def self.chat_with_history(messages, context_word = nil)
    context = if context_word
                "Ngữ cảnh: đang học từ「#{context_word}」.\n"
              else
                ""
              end

    normalized_messages = Array(messages).map do |msg|
      role = (msg[:role] || msg["role"]).to_s
      content = (msg[:content] || msg["content"]).to_s
      { role: role, content: content }
    end.reject { |m| m[:content].blank? }

    selected = []
    used_chars = 0

    normalized_messages.reverse_each do |msg|
      break if selected.length >= MAX_CHAT_MESSAGES

      role_text = msg[:role] == "user" ? "Người học" : "Trợ lý"
      line = "#{role_text}: #{msg[:content]}"
      line_size = line.length + 1
      break if used_chars + line_size > MAX_CHAT_CONTEXT_CHARS

      selected << line
      used_chars += line_size
    end

    selected.reverse!
    skipped_count = normalized_messages.length - selected.length
    skipped_notice = skipped_count.positive? ? "(Đã lược bớt #{skipped_count} tin nhắn cũ để giữ ngữ cảnh mới nhất.)\n" : ""
    formatted_messages = selected.join("\n")

    <<~PROMPT
      #{SYSTEM_RULE}

      #{context}
      Lịch sử hội thoại:
      #{skipped_notice}
      #{formatted_messages}

      Hãy trả lời câu hỏi mới nhất của người học.
    PROMPT
  end
end
