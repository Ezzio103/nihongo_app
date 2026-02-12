class GeminiSandboxController < ApplicationController
  API_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/models"

  def index
    @prompt = ""
    @result = nil
    @error = nil
    @http_status = nil
    @api_key = ""
    @model = "gemini-2.5-flash"
  end

  def run
    @prompt = params[:prompt].to_s.strip
    @api_key = params[:api_key].to_s.strip
    @model = params[:model].to_s.strip.presence || "gemini-2.5-flash"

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
          maxOutputTokens: 2048
        }
      }

      response = HTTParty.post(
        url,
        body: body.to_json,
        headers: { "Content-Type" => "application/json" },
        timeout: 60
      )

      @http_status = response.code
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
    rescue StandardError => e
      @result = nil
      @error = "Lỗi kết nối: #{e.message}"
    end

    render :index
  end
end
