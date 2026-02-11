# Gemini AI Service với failover 3 API keys
class GeminiService
  API_URL = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent"

  class << self
    def api_keys
      @api_keys ||= [
        ENV["GEMINI_API_KEY_1"],
        ENV["GEMINI_API_KEY_2"],
        ENV["GEMINI_API_KEY_3"]
      ].compact
    end

    def current_key_index
      @current_key_index ||= 0
    end

    def rotate_key!
      @current_key_index = (current_key_index + 1) % api_keys.length
    end

    # Gọi API Gemini với failover
    def call_api(prompt)
      return { success: false, error: "Chưa cấu hình API key" } if api_keys.empty?

      attempts = 0
      max_attempts = api_keys.length

      while attempts < max_attempts
        key = api_keys[current_key_index]
        result = make_request(key, prompt)

        if result[:success]
          return result
        elsif result[:rate_limited]
          rotate_key!
          attempts += 1
        else
          return result
        end
      end

      { success: false, error: "Tất cả API keys đều bị giới hạn. Vui lòng thử lại sau." }
    end

    # Giải thích từ
    def explain_word(word, phonetic = "", meaning = "")
      prompt = AiPrompts.explain_word(word, phonetic, meaning)
      call_api(prompt)
    end

    # Cho ví dụ
    def get_examples(word, phonetic = "", meaning = "")
      prompt = AiPrompts.get_examples(word, phonetic, meaning)
      call_api(prompt)
    end

    # Lấy note mẫu
    def get_template_note(word, phonetic = "", meaning = "")
      prompt = AiPrompts.template_note(word, phonetic, meaning)
      call_api(prompt)
    end

    # Tạo câu luyện dịch
    def generate_translation_sentence(word, phonetic = "", meaning = "")
      prompt = AiPrompts.generate_translation(word, phonetic, meaning)
      call_api(prompt)
    end

    # Chấm bài dịch
    def evaluate_translation(word, vietnamese_sentence, user_translation, meaning = "")
      prompt = AiPrompts.evaluate_translation(word, vietnamese_sentence, user_translation, meaning)
      call_api(prompt)
    end

    # Hỏi tự do
    def free_question(question, context_word = nil)
      prompt = AiPrompts.free_question(question, context_word)
      call_api(prompt)
    end

    # Chat với lịch sử hội thoại
    def chat(messages, context_word = nil)
      prompt = AiPrompts.chat_with_history(messages, context_word)
      call_api(prompt)
    end

    private

    def make_request(api_key, prompt)
      url = "#{API_URL}?key=#{api_key}"

      body = {
        contents: [
          {
            parts: [
              { text: prompt }
            ]
          }
        ],
        generationConfig: {
          temperature: 0.7,
          maxOutputTokens: 1024
        }
      }

      response = HTTParty.post(
        url,
        body: body.to_json,
        headers: { "Content-Type" => "application/json" },
        timeout: 30
      )

      if response.success?
        text = response.dig("candidates", 0, "content", "parts", 0, "text")
        { success: true, content: text || "Không có phản hồi từ AI." }
      elsif response.code == 429
        { success: false, rate_limited: true, error: "API key bị giới hạn" }
      else
        { success: false, error: "Lỗi API: #{response.code} - #{response.message}" }
      end
    rescue Net::OpenTimeout, Net::ReadTimeout
      { success: false, error: "Hết thời gian kết nối. Vui lòng thử lại." }
    rescue StandardError => e
      { success: false, error: "Lỗi: #{e.message}" }
    end
  end
end
