class UserApiKey < ApplicationRecord
  belongs_to :user

  validates :name, presence: true, length: { maximum: 50 }
  validates :name, uniqueness: { scope: :user_id, message: "đã tồn tại" }
  validates :api_key, presence: true
  validates :api_key, format: {
    with: /\A[A-Za-z0-9_-]+\z/,
    message: "không hợp lệ. Chỉ cho phép chữ cái, số, dấu gạch ngang và gạch dưới"
  }

  scope :active, -> { where(active: true) }

  # Lấy tất cả API keys active của user, sắp xếp theo ngày tạo
  def self.active_keys_for_user(user_id)
    where(user_id: user_id, active: true).order(created_at: :asc).pluck(:api_key)
  end
end
