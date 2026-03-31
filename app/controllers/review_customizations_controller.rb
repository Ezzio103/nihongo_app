class ReviewCustomizationsController < ApplicationController
  before_action :require_login
  before_action :set_review_customization, only: [:show, :edit, :update, :destroy, :activate]

  def index
    @review_customizations = current_user.review_customizations.order(created_at: :desc)
  end

  def show
  end

  def new
    @review_customization = current_user.review_customizations.build
  end

  def create
    @review_customization = current_user.review_customizations.build(review_customization_params)

    if @review_customization.save
      redirect_to review_customizations_path, notice: "Đã tạo cấu hình ôn tập thành công."
    else
      flash.now[:alert] = @review_customization.errors.full_messages.join(", ")
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @review_customization.update(review_customization_params)
      redirect_to review_customizations_path, notice: "Đã cập nhật cấu hình ôn tập thành công."
    else
      flash.now[:alert] = @review_customization.errors.full_messages.join(", ")
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    # Don't allow deletion if it's the active customization
    if current_user.active_review_customization_id == @review_customization.id
      redirect_to review_customizations_path, alert: "Không thể xóa cấu hình đang được sử dụng. Vui lòng hủy kích hoạt trước."
      return
    end

    @review_customization.destroy
    redirect_to review_customizations_path, notice: "Đã xóa cấu hình ôn tập."
  end

  def activate
    current_user.update!(
      use_custom_review: true,
      active_review_customization_id: @review_customization.id
    )
    redirect_to review_customizations_path, notice: "Đã kích hoạt cấu hình: #{@review_customization.name}"
  end

  def deactivate
    current_user.update!(use_custom_review: false, active_review_customization_id: nil)
    redirect_to review_customizations_path, notice: "Đã tắt chế độ ôn tập tùy chỉnh."
  end

  private

  def set_review_customization
    @review_customization = current_user.review_customizations.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect_to review_customizations_path, alert: "Không tìm thấy cấu hình ôn tập."
  end

  def review_customization_params
    params.require(:review_customization).permit(:name, :column_count, :columns_format)
  end
end
