class User < ApplicationRecord
  has_secure_password

  has_many :word_lists, dependent: :destroy
  has_many :words, through: :word_lists
  has_many :custom_prompts, dependent: :destroy
  has_many :user_api_keys, dependent: :destroy
  has_many :quiz_customizations, dependent: :destroy
  belongs_to :active_quiz_customization, class_name: 'QuizCustomization', optional: true
  has_many :review_customizations, dependent: :destroy
  belongs_to :active_review_customization, class_name: 'ReviewCustomization', optional: true

  validates :email, presence: true, uniqueness: true,
            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :username, presence: true, length: { minimum: 2, maximum: 50 }
  validates :password, length: { minimum: 6 }, if: -> { new_record? || !password.nil? }

  # quiz_mode: 0 = word_to_meaning, 1 = meaning_to_word, 2 = random
  enum :quiz_mode, { word_to_meaning: 0, meaning_to_word: 1, random_mode: 2 }

  # Timer settings validations
  validates :time_per_question, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 300 }, allow_nil: true
  validates :auto_next_delay, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 60 }, allow_nil: true
end
