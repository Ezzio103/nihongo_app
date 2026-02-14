class CustomPrompt < ApplicationRecord
  belongs_to :user

  validates :name, presence: true, length: { maximum: 50 }
  validates :prompt_template, presence: true, length: { maximum: 2000 }

  scope :ordered, -> { order(:position, :created_at) }

  # Default prompts (read-only, for display purposes)
  def self.defaults
    [
      {
        name: "Giải thích",
        description: "Giải thích nghĩa, cách dùng và ví dụ của từ",
        action: "explain",
        prompt_template: "Giải thích từ tiếng Nhật「{word}」({meaning})\n\nYêu cầu:\n1. Nghĩa chính (1-3 nghĩa thường dùng nhất)\n2. Cách dùng ngắn gọn\n3. Một câu ví dụ (tiếng Nhật + phiên âm + nghĩa tiếng Việt)\n4. Lưu ý quan trọng (nếu có)"
      },
      {
        name: "Cho ví dụ",
        description: "Cho 3 câu ví dụ sử dụng từ",
        action: "example",
        prompt_template: "Cho 3 câu ví dụ sử dụng từ「{word}」({meaning})\n\nFormat mỗi câu:\n🇯🇵 [Câu tiếng Nhật]\n📖 [Phiên âm romaji]\n🇻🇳 [Nghĩa tiếng Việt]\n🇬🇧 [Nghĩa tiếng Anh]"
      },
      {
        name: "Lấy note mẫu",
        description: "Tạo ghi chú học tập theo template",
        action: "sample_note",
        prompt_template: "Tạo ghi chú học tập cho từ「{word}」({phonetic})\n\nFormat:\n📝 NGHĨA: [1-3 nghĩa thường dùng]\n🏯 ÂM HÁN VIỆT: [nếu có]\n🇬🇧 TIẾNG ANH: [từ tương ứng]\n📌 CÂU MẪU: ..."
      },
      {
        name: "Luyện dịch",
        description: "Tạo câu tiếng Việt để luyện dịch sang tiếng Nhật",
        action: "practice",
        prompt_template: "Tạo MỘT câu tiếng Việt đơn giản sử dụng nghĩa của từ「{word}」({meaning})\nCâu phải tự nhiên, phù hợp giao tiếp hàng ngày."
      },
      {
        name: "Hỏi tự do",
        description: "Nhập câu hỏi tự do về tiếng Nhật",
        action: "free",
        prompt_template: "(Mở ô nhập để hỏi tự do)"
      }
    ]
  end

  # Substitute placeholders in template
  def render_prompt(word: "", phonetic: "", meaning: "")
    prompt_template
      .gsub("{word}", word.to_s)
      .gsub("{phonetic}", phonetic.to_s)
      .gsub("{meaning}", meaning.to_s)
  end
end
