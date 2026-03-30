class Word < ApplicationRecord
  belongs_to :word_list

  validates :word, presence: true

  # word_type: 0 = word, 1 = kanji, 2 = grammar
  enum :word_type, { vocabulary: 0, kanji: 1, grammar: 2 }

  # star: 1-4 (mức độ thuộc)
  validates :star, inclusion: { in: 1..4 }

  scope :by_star, ->(star) { where(star: star) if star.present? }
  scope :by_type, ->(type) { where(word_type: type) if type.present? }
  scope :search_word, ->(query) { where("word ILIKE :q OR phonetic ILIKE :q OR meaning ILIKE :q OR note ILIKE :q", q: "%#{query}%") if query.present? }
  scope :search_word_not, ->(query) { where.not("word ILIKE :q OR phonetic ILIKE :q OR meaning ILIKE :q OR note ILIKE :q", q: "%#{query}%") if query.present? }
  scope :ordered, -> { order(:display_order, :id) }

  before_create :set_display_order

  private

  def set_display_order
    self.display_order ||= (word_list.words.maximum(:display_order) || 0) + 1
  end
end
