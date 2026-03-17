class UserApiKeysController < ApplicationController
  before_action :require_login

  def index
    @user_api_keys = current_user.user_api_keys.order(created_at: :asc)
  end

  def create
    @user_api_key = current_user.user_api_keys.build(user_api_key_params)

    if @user_api_key.save
      render json: {
        success: true,
        message: "Đã thêm API key thành công",
        api_key: {
          id: @user_api_key.id,
          name: @user_api_key.name,
          api_key_masked: mask_api_key(@user_api_key.api_key),
          active: @user_api_key.active,
          created_at: @user_api_key.created_at.strftime("%d/%m/%Y %H:%M")
        }
      }
    else
      render json: {
        success: false,
        errors: @user_api_key.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  def update
    @user_api_key = current_user.user_api_keys.find(params[:id])

    if @user_api_key.update(user_api_key_params)
      render json: {
        success: true,
        message: "Đã cập nhật API key thành công",
        api_key: {
          id: @user_api_key.id,
          name: @user_api_key.name,
          api_key_masked: mask_api_key(@user_api_key.api_key),
          active: @user_api_key.active
        }
      }
    else
      render json: {
        success: false,
        errors: @user_api_key.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  def destroy
    @user_api_key = current_user.user_api_keys.find(params[:id])
    @user_api_key.destroy

    render json: {
      success: true,
      message: "Đã xóa API key thành công"
    }
  end

  private

  def user_api_key_params
    params.require(:user_api_key).permit(:name, :api_key, :active)
  end

  def mask_api_key(api_key)
    return "" if api_key.blank?
    return api_key if api_key.length <= 8

    "#{api_key[0..3]}...#{api_key[-4..]}"
  end
end
