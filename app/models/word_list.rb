class WordList < ApplicationRecord
  belongs_to :user
  has_many :words, dependent: :destroy

  validates :name, presence: true, length: { maximum: 100 }
end
