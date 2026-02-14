class CustomPromptsController < ApplicationController
  before_action :require_login
  before_action :set_custom_prompt, only: [:update, :destroy]

  def index
    @custom_prompts = current_user.custom_prompts.ordered
    @defaults = CustomPrompt.defaults
    @new_prompt = current_user.custom_prompts.build
  end

  def create
    @prompt = current_user.custom_prompts.build(custom_prompt_params)
    @prompt.position = (current_user.custom_prompts.maximum(:position) || 0) + 1

    if @prompt.save
      redirect_to custom_prompts_path, notice: "Đã tạo hành động nhanh mới!"
    else
      @custom_prompts = current_user.custom_prompts.ordered
      @defaults = CustomPrompt.defaults
      @new_prompt = @prompt
      flash.now[:alert] = @prompt.errors.full_messages.join(", ")
      render :index, status: :unprocessable_entity
    end
  end

  def update
    if @prompt.update(custom_prompt_params)
      respond_to do |format|
        format.html { redirect_to custom_prompts_path, notice: "Đã cập nhật!" }
        format.json { render json: { success: true } }
      end
    else
      respond_to do |format|
        format.html do
          @custom_prompts = current_user.custom_prompts.ordered
          @defaults = CustomPrompt.defaults
          @new_prompt = current_user.custom_prompts.build
          flash.now[:alert] = @prompt.errors.full_messages.join(", ")
          render :index, status: :unprocessable_entity
        end
        format.json { render json: { success: false, errors: @prompt.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @prompt.destroy
    redirect_to custom_prompts_path, notice: "Đã xóa hành động nhanh!"
  end

  private

  def set_custom_prompt
    @prompt = current_user.custom_prompts.find(params[:id])
  end

  def custom_prompt_params
    params.require(:custom_prompt).permit(:name, :prompt_template)
  end
end
