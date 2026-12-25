class WordsController < ApplicationController
  before_action :require_login
  before_action :set_word_list, except: [:search]
  before_action :set_word, only: [:show, :edit, :update, :destroy, :update_star, :update_note]

  def index
    @words = @word_list.words.ordered
    @words = @words.search_word(params[:q]) if params[:q].present?
    @words = @words.by_star(params[:star]) if params[:star].present?
    @words = @words.by_type(params[:word_type]) if params[:word_type].present?

    respond_to do |format|
      format.html
      format.json { render json: @words }
    end
  end

  def show
    # Find previous and next words in the same list (by id order)
    all_ids = @word_list.words.order(:id).pluck(:id)
    current_index = all_ids.index(@word.id)
    @prev_word_id = current_index && current_index > 0 ? all_ids[current_index - 1] : nil
    @next_word_id = current_index && current_index < all_ids.length - 1 ? all_ids[current_index + 1] : nil
    @word_position = current_index ? current_index + 1 : nil
    @total_words = all_ids.length

    respond_to do |format|
      format.html
      format.json { render json: @word }
    end
  end

  def new
    @word = @word_list.words.build
  end

  def create
    @word = @word_list.words.build(word_params)

    respond_to do |format|
      if @word.save
        format.html { redirect_to word_list_path(@word_list), notice: "Word added successfully." }
        format.json { render json: @word, status: :created }
      else
        format.html do
          flash.now[:alert] = @word.errors.full_messages.join(", ")
          render :new, status: :unprocessable_entity
        end
        format.json { render json: { errors: @word.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    respond_to do |format|
      if @word.update(word_params)
        format.html { redirect_to word_list_path(@word_list), notice: "Word updated successfully." }
        format.json { render json: @word }
      else
        format.html do
          flash.now[:alert] = @word.errors.full_messages.join(", ")
          render :edit, status: :unprocessable_entity
        end
        format.json { render json: { errors: @word.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @word.destroy

    respond_to do |format|
      format.html { redirect_to word_list_path(@word_list), notice: "Word deleted." }
      format.json { render json: { success: true } }
    end
  end

  # PATCH /word_lists/:word_list_id/words/:id/update_star
  def update_star
    star_value = params[:star].to_i

    unless star_value.between?(1, 4)
      render json: { success: false, error: "Star must be between 1 and 4." }, status: :unprocessable_entity
      return
    end

    if @word.update(star: star_value)
      respond_to do |format|
        format.html { redirect_to word_list_path(@word_list), notice: "Star updated." }
        format.json { render json: { success: true, star: @word.star } }
      end
    else
      respond_to do |format|
        format.html { redirect_to word_list_path(@word_list), alert: "Failed to update star." }
        format.json { render json: { success: false, errors: @word.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  # PATCH /word_lists/:word_list_id/words/:id/update_note
  def update_note
    if params.key?(:append) && !(params[:append].is_a?(String) && params[:append].present?)
      return render json: { success: false, errors: [ "Nội dung trống." ] }, status: :unprocessable_entity
    end

    updated = if params.key?(:append)
      @word.with_lock do
        @word.update(note: [ @word.note.presence, params[:append].to_s ].compact.join("\n\n---\n\n"))
      end
    else
      @word.update(note: params[:note])
    end

    if updated
      respond_to do |format|
        format.html { redirect_to word_list_path(@word_list), notice: "Note updated." }
        format.json { render json: { success: true, note: @word.note } }
      end
    else
      respond_to do |format|
        format.html { redirect_to word_list_path(@word_list), alert: "Failed to update note." }
        format.json { render json: { success: false, errors: @word.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  # GET /search
  # Search across all of the current user's word lists
  def search
    query = params[:q].to_s.strip

    if query.blank?
      @words = Word.none
    else
      @words = current_user.words
                           .search_word(query)
                           .includes(:word_list)
                           .ordered
    end

    @words = @words.by_star(params[:star]) if params[:star].present?
    @words = @words.by_type(params[:word_type]) if params[:word_type].present?

    respond_to do |format|
      format.html
      format.json { render json: @words.as_json(include: { word_list: { only: [:id, :name] } }) }
    end
  end

  private

  def set_word_list
    @word_list = current_user.word_lists.find(params[:word_list_id])
  rescue ActiveRecord::RecordNotFound
    redirect_to word_lists_path, alert: "Word list not found."
  end

  def set_word
    @word = @word_list.words.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect_to word_list_path(@word_list), alert: "Word not found."
  end

  def word_params
    params.require(:word).permit(:word, :phonetic, :meaning, :note, :word_type, :star, :display_order)
  end
end
