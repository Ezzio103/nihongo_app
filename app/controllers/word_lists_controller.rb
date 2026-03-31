class WordListsController < ApplicationController
  before_action :require_login
  before_action :set_word_list, only: [
    :show, :edit, :update, :destroy,
    :import_excel, :export_excel,
    :flashcards, :quiz, :quiz_answer,
    :practice_translation, :review_session, :shuffle,
    :batch_ai_action
  ]

  def index
    # Không dùng includes(:words) - chỉ cần count, không cần load tất cả words
    @word_lists = current_user.word_lists.order(updated_at: :desc).load
    # 1 query GROUP BY thay vì N queries count
    @word_counts = Word.where(word_list_id: @word_lists.map(&:id)).group(:word_list_id).count
  end

  def show
    @words = @word_list.words
    # Tìm kiếm: nếu có exclude_search thì dùng search_word_not, ngược lại dùng search_word
    if params[:q].present?
      if params[:exclude_search] == "1"
        @words = @words.search_word_not(params[:q])
      else
        @words = @words.search_word(params[:q])
      end
    end
    @words = @words.by_star(params[:star]) if params[:star].present?
    @words = @words.by_type(params[:word_type]) if params[:word_type].present?

    # Sort
    @words = case params[:sort]
             when "date" then @words.order(created_at: :desc)
             when "display_order" then @words.order(:display_order)
             else @words.order(:id)  # default = import order
             end

    @words = @words.load
    @total_word_count = @words.size

    # Range filter (after loading to work on filtered list indices)
    if params[:range_from].present? || params[:range_to].present?
      from = [params[:range_from].to_i, 1].max - 1  # convert to 0-based index
      to = params[:range_to].present? ? [params[:range_to].to_i, @total_word_count].min - 1 : @total_word_count - 1
      to = [@total_word_count - 1, to].min  # clamp to max
      from = [from, to].min  # ensure from <= to
      @words = @words[from..to] || []
      @range_from = from + 1
      @range_to = to + 1
    end
  end

  def new
    @word_list = current_user.word_lists.build
  end

  def create
    @word_list = current_user.word_lists.build(word_list_params)

    if @word_list.save
      redirect_to @word_list, notice: "Word list created successfully."
    else
      flash.now[:alert] = @word_list.errors.full_messages.join(", ")
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @word_list.update(word_list_params)
      redirect_to @word_list, notice: "Word list updated successfully."
    else
      flash.now[:alert] = @word_list.errors.full_messages.join(", ")
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @word_list.destroy
    redirect_to word_lists_path, notice: "Word list deleted."
  end

  # POST /word_lists/:id/import_excel
  def import_excel
    file = params[:file]

    unless file.present?
      redirect_to @word_list, alert: "Please select an Excel file to import."
      return
    end

    unless file.content_type.in?([
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      "application/vnd.ms-excel"
    ])
      redirect_to @word_list, alert: "Invalid file format. Please upload an .xlsx file."
      return
    end

    begin
      spreadsheet = Roo::Spreadsheet.open(file.path, extension: :xlsx)
      sheet = spreadsheet.sheet(0)

      records = []
      now = Time.current
      max_order = @word_list.words.maximum(:display_order) || 0

      # Đọc tất cả rows trước, sau đó INSERT một lần (batch insert)
      (2..sheet.last_row).each do |row_num|
        word_text = sheet.cell(row_num, 1).to_s.strip
        next if word_text.blank?

        max_order += 1
        records << {
          word: word_text,
          phonetic: sheet.cell(row_num, 2).to_s.strip,
          meaning: sheet.cell(row_num, 3).to_s.strip,
          note: sheet.cell(row_num, 4).to_s.strip,
          word_type: parse_word_type(sheet.cell(row_num, 5)),
          star: parse_star(sheet.cell(row_num, 6)),
          display_order: max_order,
          word_list_id: @word_list.id,
          created_at: now,
          updated_at: now
        }
      end

      if records.any?
        # 1 query INSERT thay vì N queries
        Word.insert_all(records)
        flash[:notice] = "Đã import thành công #{records.size} từ."
      else
        flash[:notice] = "Không có từ nào để import."
      end
    rescue StandardError => e
      flash[:alert] = "Lỗi đọc file: #{e.message}"
    end

    redirect_to @word_list
  end

  # GET /word_lists/:id/export_excel
  def export_excel
    words = @word_list.words.ordered

    package = Axlsx::Package.new
    workbook = package.workbook

    workbook.add_worksheet(name: @word_list.name.truncate(31)) do |sheet|
      # Header style
      header_style = sheet.styles.add_style(
        b: true,
        bg_color: "4472C4",
        fg_color: "FFFFFF",
        alignment: { horizontal: :center }
      )

      # Headers
      sheet.add_row ["Word", "Phonetic", "Meaning", "Note", "Type", "Star"], style: header_style

      # Data rows
      words.each do |word|
        sheet.add_row [
          word.word,
          word.phonetic,
          word.meaning,
          word.note,
          word.word_type,
          word.star
        ]
      end

      # Auto-width columns
      sheet.column_widths 20, 15, 25, 30, 12, 8
    end

    file_name = "#{@word_list.name.parameterize}-#{Date.today}.xlsx"
    send_data package.to_stream.read,
              filename: file_name,
              type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
  end

  # GET /word_lists/:id/flashcards
  def flashcards
    @words = @word_list.words.select(:id, :word, :phonetic, :meaning, :note, :star, :word_type, :word_list_id, :display_order)
    @words = @words.by_star(params[:star]) if params[:star].present?
    @words = @words.by_type(params[:word_type]) if params[:word_type].present?
    @words = apply_sort(@words)
    @words = @words.load
    @words = apply_range(@words)

    respond_to do |format|
      format.html
      format.json { render json: @words }
    end
  end

  # GET /word_lists/:id/quiz
  def quiz
    # Always include all fields when custom quiz is enabled for flexible extraction
    if current_user.use_custom_quiz && current_user.active_quiz_customization
      @words = @word_list.words.select(:id, :word, :phonetic, :meaning, :note)
    else
      @words = @word_list.words.select(:id, :word, :phonetic, :meaning)
    end

    @words = @words.by_star(params[:star]) if params[:star].present?
    @words = apply_sort(@words)
    @words = @words.load
    @words = apply_range(@words)

    if @words.empty?
      redirect_to @word_list, alert: "No words available for quiz."
      return
    end

    # Pick a random word as the question
    @question_word = @words.sample

    # Determine quiz direction based on user's quiz_mode setting
    @quiz_direction = determine_quiz_direction

    # Generate 4 options: 1 correct + 3 wrong
    @options = generate_quiz_options(@question_word, @word_list)

    # Check if custom quiz is enabled
    @custom_quiz_enabled = current_user.use_custom_quiz && current_user.active_quiz_customization.present?
    @quiz_customization = current_user.active_quiz_customization if @custom_quiz_enabled

    respond_to do |format|
      format.html
      format.json do
        render json: {
          question_word: @question_word,
          quiz_direction: @quiz_direction,
          options: @options.map { |opt| { id: opt[:id], text: opt[:text] } },
          correct_id: @question_word.id
        }
      end
    end
  end

  # POST /word_lists/:id/quiz_answer
  def quiz_answer
    word = @word_list.words.find_by(id: params[:word_id])
    selected_id = params[:selected_id].to_i

    unless word
      render json: { success: false, error: "Word not found." }, status: :not_found
      return
    end

    correct = (selected_id == word.id)

    respond_to do |format|
      format.json do
        render json: {
          correct: correct,
          correct_answer: {
            id: word.id,
            word: word.word,
            phonetic: word.phonetic,
            meaning: word.meaning
          }
        }
      end
      format.html do
        if correct
          flash[:notice] = "Correct!"
        else
          flash[:alert] = "Incorrect. The correct answer was: #{word.word} - #{word.meaning}"
        end
        redirect_to quiz_word_list_path(@word_list)
      end
    end
  end

  # GET /word_lists/:id/practice_translation
  def practice_translation
    @words = @word_list.words.select(:id, :word, :phonetic, :meaning)
    @words = apply_sort(@words)
    @words = @words.load
    @words = apply_range(@words)

    if @words.empty?
      redirect_to @word_list, alert: "No words available for practice."
      return
    end

    # Không gọi AI ở server-side - JS sẽ gọi khi user bấm nút
    respond_to do |format|
      format.html
      format.json { render json: { words: @words } }
    end
  end

  # GET /word_lists/:id/review_session
  def review_session
    # Load all word fields for flexible extraction
    @words = @word_list.words.select(:id, :word, :phonetic, :meaning, :note)

    # Apply filters
    if params[:q].present?
      if params[:exclude_search] == "1"
        @words = @words.search_word_not(params[:q])
      else
        @words = @words.search_word(params[:q])
      end
    end
    @words = @words.by_star(params[:star]) if params[:star].present?
    @words = @words.by_type(params[:word_type]) if params[:word_type].present?

    # Sort
    @words = apply_sort(@words)
    @words = @words.load
    @words = apply_range(@words)

    if @words.empty?
      redirect_to @word_list, alert: "No words available for review."
      return
    end

    # Check if custom review is enabled
    @custom_review_enabled = current_user.use_custom_review && current_user.active_review_customization.present?
    @review_customization = current_user.active_review_customization if @custom_review_enabled

    respond_to do |format|
      format.html
      format.json { render json: { words: @words } }
    end
  end

  # POST /word_lists/:id/shuffle
  def shuffle
    # Lấy IDs và xáo trộn
    word_ids = @word_list.words.pluck(:id).shuffle

    if word_ids.any?
      # 1 query UPDATE thay vì N queries update_column
      case_sql = word_ids.each_with_index.map { |id, i| "WHEN #{id} THEN #{i + 1}" }.join(" ")
      Word.where(id: word_ids).update_all("display_order = CASE id #{case_sql} END")
    end

    respond_to do |format|
      format.html { redirect_to @word_list, notice: "Words shuffled successfully." }
      format.json { render json: { success: true, message: "Words shuffled." } }
    end
  end

  # POST /word_lists/:id/batch_ai_action
  # Process a single word's AI action (called repeatedly from JS)
  def batch_ai_action
    word = @word_list.words.find_by(id: params[:word_id])
    unless word
      render json: { success: false, error: "Không tìm thấy từ." }, status: :not_found
      return
    end

    action_type = params[:action_type].to_s
    result = case action_type
             when "explain"
               GeminiService.explain_word(word.word, word.phonetic.to_s, word.meaning.to_s, user_id: current_user.id)
             when "example"
               GeminiService.get_examples(word.word, word.phonetic.to_s, word.meaning.to_s, user_id: current_user.id)
             when "sample_note"
               GeminiService.get_template_note(word.word, word.phonetic.to_s, word.meaning.to_s, user_id: current_user.id)
             when "custom"
               prompt = current_user.custom_prompts.find_by(id: params[:custom_prompt_id])
               unless prompt
                 render json: { success: false, error: "Không tìm thấy prompt." }, status: :not_found
                 return
               end
               rendered = prompt.render_prompt(word: word.word, phonetic: word.phonetic.to_s, meaning: word.meaning.to_s)
               full_prompt = "#{AiPrompts::SYSTEM_RULE}\n\n#{rendered}"
               GeminiService.call_api(full_prompt, user_id: current_user.id)
             else
               { success: false, content: nil, error: "Hành động không hợp lệ." }
             end

    if result[:success] && result[:content].present?
      # Append to word note
      current_note = word.note.to_s
      separator = current_note.present? ? "\n\n---\n\n" : ""
      new_note = current_note + separator + result[:content]
      word.update!(note: new_note)

      render json: { success: true, word_id: word.id, response: result[:content], note: new_note }
    else
      # Trả về rate_limited flag để client có thể retry
      render json: {
        success: false,
        word_id: word.id,
        error: result[:error] || "Lỗi khi gọi AI.",
        rate_limited: result[:rate_limited] || false
      }
    end
  end

  private

  def set_word_list
    @word_list = current_user.word_lists.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect_to word_lists_path, alert: "Word list not found."
  end

  def word_list_params
    params.require(:word_list).permit(:name, :description)
  end

  def parse_word_type(value)
    return 0 if value.blank?
    case value.to_s.strip.downcase
    when "kanji", "1" then 1
    when "grammar", "2" then 2
    else 0 # vocabulary
    end
  end

  def parse_star(value)
    return 1 if value.blank?
    star = value.to_i
    star.between?(1, 4) ? star : 1
  end

  def apply_sort(scope)
    case params[:sort]
    when "date" then scope.order(created_at: :desc)
    when "display_order" then scope.order(:display_order)
    else scope.order(:id)
    end
  end

  def apply_range(words_array)
    return words_array unless params[:range_from].present? || params[:range_to].present?
    total = words_array.size
    return words_array if total == 0

    from = [params[:range_from].to_i, 1].max - 1
    to = params[:range_to].present? ? [params[:range_to].to_i, total].min - 1 : total - 1
    to = [total - 1, to].min
    from = [from, to].min
    words_array[from..to] || []
  end

  def determine_quiz_direction
    case current_user.quiz_mode
    when "word_to_meaning"
      :word_to_meaning
    when "meaning_to_word"
      :meaning_to_word
    when "random_mode"
      [:word_to_meaning, :meaning_to_word].sample
    else
      :word_to_meaning
    end
  end

  def generate_quiz_options(correct_word, word_list)
    # Lấy 3 đáp án sai ngẫu nhiên từ cùng list (1 query với RANDOM + LIMIT)
    wrong_answers = word_list.words
                             .where.not(id: correct_word.id)
                             .order(Arel.sql("RANDOM()"))
                             .limit(3)
                             .select(:id, :word, :phonetic, :meaning)
                             .to_a

    # Nếu không đủ, lấy thêm từ các list khác (1 query)
    if wrong_answers.length < 3
      needed = 3 - wrong_answers.length
      exclude_ids = wrong_answers.map(&:id) + [correct_word.id]
      more_words = current_user.words
                               .where.not(id: exclude_ids)
                               .order(Arel.sql("RANDOM()"))
                               .limit(needed)
                               .select(:id, :word, :phonetic, :meaning)
                               .to_a
      wrong_answers += more_words
    end

    # Determine the text field based on quiz direction
    quiz_direction = determine_quiz_direction

    options = wrong_answers.map do |w|
      text = quiz_direction == :word_to_meaning ? w.meaning : w.word
      { id: w.id, text: text }
    end

    # Add correct answer
    correct_text = quiz_direction == :word_to_meaning ? correct_word.meaning : correct_word.word
    options << { id: correct_word.id, text: correct_text }

    # Shuffle options
    options.shuffle
  end
end
