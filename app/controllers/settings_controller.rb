class SettingsController < ApplicationController
  before_action :require_login

  def edit
    @user = current_user
  end

  def update
    @user = current_user

    if @user.update(settings_params)
      respond_to do |format|
        format.html { redirect_to edit_settings_path, notice: "Settings updated successfully." }
        format.json { render json: { success: true, quiz_mode: @user.quiz_mode } }
      end
    else
      respond_to do |format|
        format.html do
          flash.now[:alert] = @user.errors.full_messages.join(", ")
          render :edit, status: :unprocessable_entity
        end
        format.json { render json: { success: false, errors: @user.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  private

  def settings_params
    params.require(:user).permit(:quiz_mode, :quiz_timer_enabled, :time_per_question, :auto_next_delay)
  end
end
