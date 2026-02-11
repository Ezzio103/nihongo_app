class DashboardController < ApplicationController
  before_action :require_login

  def index
    @word_lists = current_user.word_lists.includes(:words).order(updated_at: :desc)
    @general_note = current_user.general_note
    @total_words = current_user.words.count
    @total_lists = current_user.word_lists.count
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
