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
      Cách đọc: #{phonetic}. Chọn tình huống đời thường N3-N2 sao cho từ này là lựa chọn tự nhiên khi dịch sang tiếng Nhật.
      Nêu rõ chủ thể và thời điểm nếu cần. Không chèn chữ Nhật, gợi ý hoặc lời dẫn.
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
      1. Đánh giá đúng nghĩa, ngữ pháp và độ tự nhiên. Chấp nhận các bản dịch tương đương.
      Nếu không dùng từ đang học, phân biệt bản dịch đúng với việc chưa luyện đúng từ.
      Chỉ rõ điểm cần sửa quan trọng nhất và giải thích ngắn bằng tiếng Việt.
      2. Dựa vào cách dịch của người học, hoàn thiện câu theo hướng họ đang dịch (nếu có thể)
      3. Cho một câu mẫu tự nhiên, ưu tiên dùng từ đang học. Nếu bài đã tốt, giữ nguyên hoặc sửa tối thiểu.
      4. Đọc lại từng cụm trong câu mẫu rồi phiên âm chính xác bằng romaji Hepburn. Dòng phiên âm chỉ dùng chữ Latin, dấu câu và khoảng trắng, không lẫn kanji hay kana.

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

  # Retain complete user/model pairs before the latest question, newest first.
  def self.chat_with_history(messages, context_word = nil)
    instruction = SYSTEM_RULE.dup
    instruction << "\nĐang học: #{context_word}." if context_word.present?
    instruction << "\nDựa vào hội thoại trước để trả lời câu hỏi tiếp theo, kể cả khi người học hỏi tắt."
    remaining = MAX_CHAT_CONTEXT_CHARS
    turns = []
    messages.last(MAX_CHAT_MESSAGES).reverse_each do |message|
      break unless message.respond_to?(:key?)
      role = turns.size.even? ? "user" : "assistant"
      break unless message[:role] == role
      text = message[:content]
      break unless text.is_a?(String) && text.present? && text.size <= remaining

      turns << { role: role == "user" ? "user" : "model", parts: [ { text: text } ] }
      remaining -= text.size
    end
    turns.pop if turns.size.even?
    { systemInstruction: { parts: [ { text: instruction } ] }, contents: turns.reverse }
  end
end
