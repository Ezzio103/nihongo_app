class GeminiSandboxController < ApplicationController
  def index
    @prompt = ""
    @result = nil
    @error = nil
    @keys_count = GeminiService.api_keys.length
  end

  def run
    @prompt = params[:prompt].to_s.strip
    @keys_count = GeminiService.api_keys.length

    if @prompt.blank?
      @result = nil
      @error = "Vui lòng nhập prompt để test Gemini."
      render :index, status: :unprocessable_entity
      return
    end

    response = GeminiService.call_api(@prompt)
    if response[:success]
      @result = response[:content]
      @error = nil
    else
      @result = nil
      @error = response[:error]
    end

    render :index
  end
end
