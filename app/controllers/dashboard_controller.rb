class DashboardController < ApplicationController
  before_action :require_login

  def index
    # 1 query: load all word lists (không eager load words - chỉ cần count)
    @word_lists = current_user.word_lists.order(updated_at: :desc).load
    word_list_ids = @word_lists.map(&:id)

    if word_list_ids.any?
      # 1 query: đếm số từ mỗi list (dùng GROUP BY thay vì N queries)
      @word_counts = Word.where(word_list_id: word_list_ids).group(:word_list_id).count
      # 1 query: đếm theo star (lấy cả total và mastered trong 1 query)
      star_counts = Word.where(word_list_id: word_list_ids).group(:star).count
      @total_words = star_counts.values.sum
      @total_mastered = star_counts[4] || 0
    else
      @word_counts = {}
      @total_words = 0
      @total_mastered = 0
    end

    @total_lists = @word_lists.size # đã load, không query thêm
    @general_note = current_user.general_note
    @recent_lists = @word_lists.first(6) # đã load, lấy từ memory
    # Tổng cộng: 3 queries thay vì N+1
  end

  def show_general_note
    render json: { general_note: current_user.general_note || "" }
  end

  def update_general_note
    new_note = if params[:append] == "true" || params[:append] == true
                 current_note = current_user.general_note || ""
                 current_note.present? ? current_note + "\n\n---\n\n" + params[:general_note].to_s : params[:general_note].to_s
               else
                 params[:general_note]
               end

    if current_user.update(general_note: new_note)
      respond_to do |format|
        format.html { redirect_to root_path, notice: "Đã cập nhật ghi chú." }
        format.json { render json: { success: true, general_note: current_user.general_note } }
      end
    else
      respond_to do |format|
        format.html { redirect_to root_path, alert: "Lỗi khi cập nhật ghi chú." }
        format.json { render json: { success: false, errors: current_user.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end
end
