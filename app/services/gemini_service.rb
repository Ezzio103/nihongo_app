# Gemini AI Service với failover multiple API keys
# Tối ưu: random key selection cho concurrent requests, không memoize api_keys, tăng timeout, xử lý lỗi tốt hơn
class GeminiService
  API_URL = "https://generativelanguage.googleapis.com/v1beta/models/gemini-3-flash-preview:generateContent"

  class << self
    # Không memoize - luôn đọc fresh từ ENV để tránh cache rỗng khi boot
    def api_keys
      [
        ENV["GEMINI_API_KEY_1"],
        ENV["GEMINI_API_KEY_2"],
        ENV["GEMINI_API_KEY_3"]
      ].compact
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

    # Gọi API Gemini với failover - thử tất cả keys trước khi báo lỗi
    # Tham số user_id: ID của user để lấy user API keys (nếu có)
    # Sử dụng random key selection để hỗ trợ concurrent requests
    def call_api(prompt, user_id: nil)
      keys = all_available_keys(user_id)
      if keys.empty?
        Rails.logger.error "[GeminiService] Không có API key nào được cấu hình!"
        return { success: false, error: "Chưa cấu hình API key. Kiểm tra GEMINI_API_KEY_1/2/3 trong Environment Variables hoặc thêm API key cá nhân." }
      end

      # Tạo danh sách thử nghiệm với thứ tự ngẫu nhiên để hỗ trợ concurrent requests
      # Mỗi request sẽ có cơ hội sử dụng key khác nhau khi chạy song song
      shuffled_keys = keys.shuffle
      attempts = 0
      max_attempts = shuffled_keys.length
      last_error = nil

      shuffled_keys.each_with_index do |key, index|
        result = make_request(key, prompt)

        if result[:success]
          return result
        elsif result[:rate_limited]
          Rails.logger.warn "[GeminiService] Key #{index + 1}/#{max_attempts} bị rate limit, thử key khác..."

          # Exponential backoff: chờ trước khi thử key tiếp theo
          # Delay: 1s, 2s, 4s, 8s, ... (tối đa 30s)
          delay = [2 ** attempts, 30].min
          Rails.logger.info "[GeminiService] Chờ #{delay}s trước khi thử key tiếp theo..."
          sleep(delay)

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
          maxOutputTokens: 4096
        }
      }

      Rails.logger.info "[GeminiService] Gọi API với key ...#{api_key[-6..]}"

      response = HTTParty.post(
        url,
        body: body.to_json,
        headers: { "Content-Type" => "application/json" },
        timeout: 60
      )

      if response.success?
        text = response.dig("candidates", 0, "content", "parts", 0, "text")
        { success: true, content: text || "Không có phản hồi từ AI." }
      elsif response.code == 429
        { success: false, rate_limited: true, error: "API key bị giới hạn (429)" }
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
