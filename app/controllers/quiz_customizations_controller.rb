class QuizCustomizationsController < ApplicationController
  before_action :require_login
  before_action :set_quiz_customization, only: [:show, :edit, :update, :destroy, :activate]

  def index
    @quiz_customizations = current_user.quiz_customizations.order(created_at: :desc)
  end

  def show
  end

  def new
    @quiz_customization = current_user.quiz_customizations.build
  end

  def create
    @quiz_customization = current_user.quiz_customizations.build(quiz_customization_params)

    if @quiz_customization.save
      redirect_to quiz_customizations_path, notice: "Đã tạo cấu hình trắc nghiệm thành công."
    else
      flash.now[:alert] = @quiz_customization.errors.full_messages.join(", ")
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @quiz_customization.update(quiz_customization_params)
      redirect_to quiz_customizations_path, notice: "Đã cập nhật cấu hình trắc nghiệm thành công."
    else
      flash.now[:alert] = @quiz_customization.errors.full_messages.join(", ")
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    # Don't allow deletion if it's the active customization
    if current_user.active_quiz_customization_id == @quiz_customization.id
      redirect_to quiz_customizations_path, alert: "Không thể xóa cấu hình đang được sử dụng. Vui lòng hủy kích hoạt trước."
      return
    end

    @quiz_customization.destroy
    redirect_to quiz_customizations_path, notice: "Đã xóa cấu hình trắc nghiệm."
  end

  def activate
    current_user.update!(
      use_custom_quiz: true,
      active_quiz_customization_id: @quiz_customization.id
    )
    redirect_to quiz_customizations_path, notice: "Đã kích hoạt cấu hình: #{@quiz_customization.name}"
  end

  def deactivate
    current_user.update!(use_custom_quiz: false, active_quiz_customization_id: nil)
    redirect_to quiz_customizations_path, notice: "Đã tắt chế độ trắc nghiệm tùy chỉnh."
  end

  private

  def set_quiz_customization
    @quiz_customization = current_user.quiz_customizations.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect_to quiz_customizations_path, alert: "Không tìm thấy cấu hình trắc nghiệm."
  end

  def quiz_customization_params
    params.require(:quiz_customization).permit(:name, :question_format, :answer_format, :explanation_format)
  end
end
