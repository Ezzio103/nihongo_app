class AiController < ApplicationController
  before_action :require_login

  # POST /ai/chat
  def chat
    messages = params[:messages]
    if messages.blank? && params[:message].present?
      messages = [ { role: "user", content: params[:message] } ]
    end

    unless messages.is_a?(Array) && messages.last.respond_to?(:key?) &&
           messages.last[:role] == "user" && messages.last[:content].is_a?(String) && messages.last[:content].present?
      render json: { success: false, error: "Tin nhắn không được để trống." }, status: :unprocessable_entity
      return
    end
    if messages.last[:content].length > AiPrompts::MAX_CHAT_CONTEXT_CHARS
      render json: { success: false, error: "Câu hỏi quá dài. Hãy chia thành các phần nhỏ hơn." }, status: :unprocessable_entity
      return
    end

    context_word = params[:context_word].to_s.strip.first(500)
    result = GeminiService.chat(messages, context_word, user_id: current_user.id)
    render json: { success: result[:success], response: result[:content], error: result[:error] }
  end

  # POST /ai/explain
  def explain
    word = params[:word].to_s.strip
    phonetic = params[:phonetic].to_s.strip
    meaning = params[:meaning].to_s.strip

    if word.blank?
      render json: { success: false, error: "Từ không được để trống." }, status: :unprocessable_entity
      return
    end

    result = GeminiService.explain_word(word, phonetic, meaning, user_id: current_user.id)
    render json: { success: result[:success], response: result[:content], error: result[:error] }
  end

  # POST /ai/examples
  def examples
    word = params[:word].to_s.strip
    phonetic = params[:phonetic].to_s.strip
    meaning = params[:meaning].to_s.strip

    if word.blank?
      render json: { success: false, error: "Từ không được để trống." }, status: :unprocessable_entity
      return
    end

    result = GeminiService.get_examples(word, phonetic, meaning, user_id: current_user.id)
    render json: { success: result[:success], response: result[:content], error: result[:error] }
  end

  # POST /ai/template_note
  def template_note
    word = params[:word].to_s.strip
    phonetic = params[:phonetic].to_s.strip
    meaning = params[:meaning].to_s.strip

    if word.blank?
      render json: { success: false, error: "Từ không được để trống." }, status: :unprocessable_entity
      return
    end

    result = GeminiService.get_template_note(word, phonetic, meaning, user_id: current_user.id)
    render json: { success: result[:success], response: result[:content], error: result[:error] }
  end

  # POST /ai/translation_sentence
  def translation_sentence
    word = params[:word].to_s.strip
    phonetic = params[:phonetic].to_s.strip
    meaning = params[:meaning].to_s.strip

    if word.blank?
      render json: { success: false, error: "Từ không được để trống." }, status: :unprocessable_entity
      return
    end

    result = GeminiService.generate_translation_sentence(word, phonetic, meaning, user_id: current_user.id)
    render json: { success: result[:success], response: result[:content], error: result[:error] }
  end

  # POST /ai/evaluate_translation
  def evaluate_translation
    word = params[:word].to_s.strip
    vietnamese_sentence = params[:vietnamese_sentence].to_s.strip
    user_translation = params[:user_translation].to_s.strip
    meaning = params[:meaning].to_s.strip

    if vietnamese_sentence.blank? || user_translation.blank?
      render json: { success: false, error: "Cần cả câu gốc và bản dịch." }, status: :unprocessable_entity
      return
    end

    result = GeminiService.evaluate_translation(word, vietnamese_sentence, user_translation, meaning, user_id: current_user.id)
    render json: { success: result[:success], response: result[:content], error: result[:error] }
  end

  # POST /ai/custom_prompt
  def custom_prompt
    prompt = current_user.custom_prompts.find_by(id: params[:custom_prompt_id])
    unless prompt
      render json: { success: false, error: "Không tìm thấy prompt." }, status: :not_found
      return
    end

    word = params[:word].to_s.strip
    phonetic = params[:phonetic].to_s.strip
    meaning = params[:meaning].to_s.strip

    rendered = prompt.render_prompt(word: word, phonetic: phonetic, meaning: meaning)
    full_prompt = "#{AiPrompts::SYSTEM_RULE}\n\n#{rendered}"

    result = GeminiService.call_api(full_prompt, user_id: current_user.id)
    render json: { success: result[:success], response: result[:content], error: result[:error] }
  end
end
