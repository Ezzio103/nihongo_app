class GeminiSandboxController < ApplicationController
  API_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/models"

  def index
    @prompt = ""
    @result = nil
    @error = nil
    @http_status = nil
    @api_key = ""
    @model = "gemini-3-flash-preview"
    @debug_info = nil
  end

  def run
    @prompt = params[:prompt].to_s.strip
    @api_key = params[:api_key].to_s.strip
    @model = params[:model].to_s.strip.presence || "gemini-3-flash-preview"
    @debug_info = nil

    if @prompt.blank?
      @result = nil
      @error = "Vui lòng nhập prompt để test Gemini."
      render :index, status: :unprocessable_entity
      return
    end

    if @api_key.blank?
      @result = nil
      @error = "Vui lòng nhập Gemini API key để test."
      render :index, status: :unprocessable_entity
      return
    end

    begin
      url = "#{API_BASE_URL}/#{@model}:generateContent?key=#{@api_key}"
      body = {
        contents: [
          {
            parts: [
              { text: @prompt }
            ]
          }
        ],
        generationConfig: {
          temperature: 0.7,
          maxOutputTokens: 4096
        }
      }

      key_tail = @api_key.length >= 6 ? @api_key[-6..] : @api_key
      Rails.logger.info("[GeminiSandbox] START request_id=#{request.request_id} model=#{@model} key_tail=#{key_tail} prompt_length=#{@prompt.length}")

      response = HTTParty.post(
        url,
        body: body.to_json,
        headers: { "Content-Type" => "application/json" },
        timeout: 60
      )

      @http_status = response.code
      raw_response = response.parsed_response
      @debug_info = {
        request_id: request.request_id,
        model: @model,
        key_tail: key_tail,
        prompt_length: @prompt.length,
        http_status: response.code,
        response: raw_response
      }

      Rails.logger.info("[GeminiSandbox] END request_id=#{request.request_id} status=#{response.code} body=#{raw_response.to_json}")

      if response.success?
        @result = response.dig("candidates", 0, "content", "parts", 0, "text") || "Không có nội dung trả về."
        @error = nil
      else
        error_message = response.dig("error", "message") || response.parsed_response.to_s
        @result = nil
        @error = "Gemini trả lỗi HTTP #{response.code}: #{error_message}"
      end
    rescue Net::OpenTimeout, Net::ReadTimeout => e
      @result = nil
      @error = "Timeout: #{e.class.name}"
      @debug_info = {
        request_id: request.request_id,
        model: @model,
        prompt_length: @prompt.length,
        error_class: e.class.name,
        error_message: e.message
      }
      Rails.logger.error("[GeminiSandbox] TIMEOUT request_id=#{request.request_id} #{e.class.name}: #{e.message}")
    rescue StandardError => e
      @result = nil
      @error = "Lỗi kết nối: #{e.message}"
      @debug_info = {
        request_id: request.request_id,
        model: @model,
        prompt_length: @prompt.length,
        error_class: e.class.name,
        error_message: e.message
      }
      Rails.logger.error("[GeminiSandbox] ERROR request_id=#{request.request_id} #{e.class.name}: #{e.message}")
    end

    render :index
  end
end
