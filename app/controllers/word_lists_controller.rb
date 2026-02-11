class WordListsController < ApplicationController
  before_action :require_login
  before_action :set_word_list, only: [
    :show, :edit, :update, :destroy,
    :import_excel, :export_excel,
    :flashcards, :quiz, :quiz_answer,
    :practice_translation, :shuffle
  ]

  def index
    @word_lists = current_user.word_lists.includes(:words).order(updated_at: :desc)
  end

  def show
    @words = @word_list.words.ordered
    @words = @words.search_word(params[:q]) if params[:q].present?
    @words = @words.by_star(params[:star]) if params[:star].present?
    @words = @words.by_type(params[:word_type]) if params[:word_type].present?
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

      imported_count = 0
      errors = []

      # Expect headers in row 1: word, phonetic, meaning, note, word_type, star
      (2..sheet.last_row).each do |row_num|
        word_data = {
          word: sheet.cell(row_num, 1).to_s.strip,
          phonetic: sheet.cell(row_num, 2).to_s.strip,
          meaning: sheet.cell(row_num, 3).to_s.strip,
          note: sheet.cell(row_num, 4).to_s.strip,
          word_type: parse_word_type(sheet.cell(row_num, 5)),
          star: parse_star(sheet.cell(row_num, 6))
        }

        next if word_data[:word].blank?

        word = @word_list.words.build(word_data)
        if word.save
          imported_count += 1
        else
          errors << "Row #{row_num}: #{word.errors.full_messages.join(', ')}"
        end
      end

      if errors.any?
        flash[:notice] = "Imported #{imported_count} words. #{errors.length} errors."
        flash[:alert] = errors.first(5).join("; ")
      else
        flash[:notice] = "Successfully imported #{imported_count} words."
      end
    rescue StandardError => e
      flash[:alert] = "Error reading file: #{e.message}"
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
    @words = @word_list.words.ordered
    @words = @words.by_star(params[:star]) if params[:star].present?
    @words = @words.by_type(params[:word_type]) if params[:word_type].present?

    respond_to do |format|
      format.html
      format.json { render json: @words }
    end
  end

  # GET /word_lists/:id/quiz
  def quiz
    @words = @word_list.words.ordered
    @words = @words.by_star(params[:star]) if params[:star].present?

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
    @words = @word_list.words.ordered

    if @words.empty?
      redirect_to @word_list, alert: "No words available for practice."
      return
    end

    # Pick a random word to practice
    @practice_word = @words.sample

    # Generate a sentence using AI
    @sentence_result = GeminiService.generate_translation_sentence(@practice_word.word, @practice_word.phonetic, @practice_word.meaning)
    if @sentence_result[:success]
      @sentence = @sentence_result[:content]
    else
      @sentence = nil
      flash.now[:alert] = "Không thể tạo câu luyện dịch: #{@sentence_result[:error]}"
    end

    respond_to do |format|
      format.html
      format.json do
        render json: {
          word: @practice_word,
          sentence: @sentence
        }
      end
    end
  end

  # POST /word_lists/:id/shuffle
  def shuffle
    words = @word_list.words.to_a.shuffle

    ActiveRecord::Base.transaction do
      words.each_with_index do |word, index|
        word.update_column(:display_order, index + 1)
      end
    end

    respond_to do |format|
      format.html { redirect_to @word_list, notice: "Words shuffled successfully." }
      format.json { render json: { success: true, message: "Words shuffled." } }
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
    # Try to get wrong answers from the same list first
    same_list_words = word_list.words.where.not(id: correct_word.id).to_a

    # If not enough in the same list, pull from other user lists
    if same_list_words.length < 3
      other_words = current_user.words
                                .where.not(id: correct_word.id)
                                .where.not(word_list_id: word_list.id)
                                .to_a
      same_list_words += other_words
    end

    # If still not enough from user's own words, use what we have
    wrong_answers = same_list_words.uniq(&:id).sample(3)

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
