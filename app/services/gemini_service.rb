# Gemini AI Service với failover 3 API keys
# Đã tối ưu: không memoize api_keys để tránh cache rỗng, tăng timeout, xử lý lỗi tốt hơn
class GeminiService
  MODEL = ENV["GEMINI_MODEL"].presence || "gemini-3.5-flash-lite"
  API_URL = "https://generativelanguage.googleapis.com/v1beta/models/#{MODEL}:generateContent"

  class << self
    # Không memoize - luôn đọc fresh từ ENV để tránh cache rỗng khi boot
    def api_keys
      [
        ENV["GEMINI_API_KEY_1"],
        ENV["GEMINI_API_KEY_2"],
        ENV["GEMINI_API_KEY_3"]
      ].compact_blank
    end

    # Lấy user API keys nếu có
    def user_api_keys(user_id)
      return [] if user_id.nil?
      UserApiKey.active_keys_for_user(user_id)
    end

    # Kết hợp system keys và user keys
    def all_available_keys(user_id = nil)
      keys = api_keys
      if user_id
        user_keys = user_api_keys(user_id)
        keys = keys + user_keys if user_keys.any?
      end
      keys
    end

    def current_key_index
      @current_key_index ||= 0
    end

    def rotate_key!
      @current_key_index = (@current_key_index || 0) + 1
    end

    # Gọi API Gemini với failover - thử tất cả keys trước khi báo lỗi
    # Tham số user_id: ID của user để lấy user API keys (nếu có)
    def call_api(prompt, user_id: nil)
      keys = all_available_keys(user_id)
      if keys.empty?
        Rails.logger.error "[GeminiService] Không có API key nào được cấu hình!"
        return { success: false, error: "Chưa cấu hình API key. Kiểm tra GEMINI_API_KEY_1/2/3 trong Environment Variables hoặc thêm API key cá nhân." }
      end

      attempts = 0
      max_attempts = keys.length
      last_error = nil

      while attempts < max_attempts
        key = keys[current_key_index % keys.length]
        result = make_request(key, prompt)

        if result[:success]
          return result
        elsif result[:rate_limited]
          Rails.logger.warn "[GeminiService] Key #{current_key_index + 1} bị rate limit, chuyển key..."

          return result if attempts + 1 >= max_attempts

          # Exponential backoff: chờ trước khi thử key tiếp theo
          # Delay: 1s, 2s, 4s, 8s, ... (tối đa 30s)
          delay = [2 ** attempts, 30].min
          Rails.logger.info "[GeminiService] Chờ #{delay}s trước khi thử key tiếp theo..."
          sleep(delay)

          rotate_key!
          attempts += 1
          last_error = result[:error]
        else
          last_error = result[:error]
          # Thử key khác cho lỗi 403 (quota/invalid key)
          if result[:error]&.include?("403")
            # Cũng áp dụng delay cho 403 errors
            delay = [2 ** attempts, 30].min
            Rails.logger.info "[GeminiService] Chờ #{delay}s trước khi thử key tiếp theo..."
            sleep(delay)

            rotate_key!
            attempts += 1
          else
            return result
          end
        end
      end

      { success: false, rate_limited: true, error: "Tất cả API keys đều bị giới hạn. Lỗi cuối: #{last_error}" }
    end

    # Giải thích từ
    def explain_word(word, phonetic = "", meaning = "", user_id: nil)
      prompt = AiPrompts.explain_word(word, phonetic, meaning)
      call_api(prompt, user_id: user_id)
    end

    # Cho ví dụ
    def get_examples(word, phonetic = "", meaning = "", user_id: nil)
      prompt = AiPrompts.get_examples(word, phonetic, meaning)
      call_api(prompt, user_id: user_id)
    end

    # Lấy note mẫu
    def get_template_note(word, phonetic = "", meaning = "", user_id: nil)
      prompt = AiPrompts.template_note(word, phonetic, meaning)
      call_api(prompt, user_id: user_id)
    end

    # Tạo câu luyện dịch
    def generate_translation_sentence(word, phonetic = "", meaning = "", user_id: nil)
      prompt = AiPrompts.generate_translation(word, phonetic, meaning)
      call_api(prompt, user_id: user_id)
    end

    # Chấm bài dịch
    def evaluate_translation(word, vietnamese_sentence, user_translation, meaning = "", user_id: nil)
      prompt = AiPrompts.evaluate_translation(word, vietnamese_sentence, user_translation, meaning)
      call_api(prompt, user_id: user_id)
    end

    # Hỏi tự do
    def free_question(question, context_word = nil, user_id: nil)
      prompt = AiPrompts.free_question(question, context_word)
      call_api(prompt, user_id: user_id)
    end

    # Chat với lịch sử hội thoại
    def chat(messages, context_word = nil, user_id: nil)
      prompt = AiPrompts.chat_with_history(messages, context_word)
      call_api(prompt, user_id: user_id)
    end

    private

    def make_request(api_key, prompt)
      payload = prompt.is_a?(Hash) ? prompt : { contents: [ { role: "user", parts: [ { text: prompt } ] } ] }
      body = payload.merge(generationConfig: { maxOutputTokens: 4096 })
      response = HTTParty.post(
        API_URL,
        body: body.to_json,
        headers: { "Content-Type" => "application/json", "x-goog-api-key" => api_key },
        timeout: 20
      )

      if response.success?
        parts = response.dig("candidates", 0, "content", "parts") || []
        text = parts.filter_map { |part| part["text"] unless part["thought"] }.join.strip
        return { success: false, error: "Gemini không trả về nội dung. Hãy thử diễn đạt lại." } if text.empty?

        { success: true, content: text }
      elsif response.code == 429
        { success: false, rate_limited: true, error: "API key bị giới hạn (429)" }
      elsif response.code == 400 && response.dig("error", "message").to_s.match?(/api key not valid|invalid api key/i)
        { success: false, rate_limited: true, error: "API key không hợp lệ." }
      elsif response.code == 403
        { success: false, rate_limited: true, error: "API key bị từ chối (403)" }
      else
        error_message = begin
          parsed = response.parsed_response
          parsed.is_a?(Hash) ? (parsed.dig("error", "message") || "#{response.code}") : "#{response.code}"
        rescue
          "#{response.code} - #{response.message}"
        end

        # Check if error message indicates high demand or resource exhaustion
        is_high_demand = error_message.to_s.downcase.include?("high demand") ||
                        error_message.to_s.downcase.include?("resource_exhausted") ||
                        (response.code == 503) # Service unavailable

        if is_high_demand
          Rails.logger.warn "[GeminiService] High demand/resource exhausted: #{error_message}"
          { success: false, rate_limited: true, error: "API đang quá tải (high demand): #{error_message}" }
        else
          Rails.logger.error "[GeminiService] Lỗi API: #{error_message}"
          { success: false, error: "Lỗi API: #{error_message}" }
        end
      end
    rescue Net::OpenTimeout, Net::ReadTimeout => e
      Rails.logger.warn "[GeminiService] Timeout: #{e.message}"
      # Timeout nên được retry như rate limit
      { success: false, rate_limited: true, error: "Hết thời gian kết nối (#{e.class.name}). Đang thử lại..." }
    rescue Errno::ECONNREFUSED, Errno::ECONNRESET, SocketError => e
      Rails.logger.error "[GeminiService] Network error: #{e.message}"
      { success: false, error: "Lỗi kết nối mạng: #{e.message}" }
    rescue StandardError => e
      Rails.logger.error "[GeminiService] Unexpected error: #{e.class.name} - #{e.message}"
      { success: false, error: "Lỗi: #{e.message}" }
    end
  end
end
