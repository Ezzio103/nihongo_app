class QuizCustomization < ApplicationRecord
  belongs_to :user
  has_many :users_using, class_name: 'User', foreign_key: 'active_quiz_customization_id', dependent: :nullify

  validates :name, presence: true, uniqueness: { scope: :user_id }

  # Format fields store JSON arrays of extraction rules
  # Each rule is a hash with: { marker: "🇻🇳", index: 2 }
  # marker: the text/character to search for
  # index: which occurrence to use (1-based, 0 = all)

  def question_rules
    parse_format(question_format)
  end

  def answer_rules
    parse_format(answer_format)
  end

  def explanation_rules
    parse_format(explanation_format)
  end

  def question_rules=(rules)
    self.question_format = rules.to_json
  end

  def answer_rules=(rules)
    self.answer_format = rules.to_json
  end

  def explanation_rules=(rules)
    self.explanation_format = rules.to_json
  end

  # Extract text from note based on rules
  # Returns combined text from all matching rules
  def extract_text(note, rules)
    return "" if note.blank? || rules.blank?

    results = []
    rules.each do |rule|
      marker = rule['marker']
      index = rule['index'].to_i

      next if marker.blank?

      # Find all lines containing the marker
      lines = note.split("\n").select { |line| line.include?(marker) }

      if lines.any?
        if index > 0 && index <= lines.length
          # Get specific occurrence (1-based index)
          results << lines[index - 1].strip
        elsif index == 0
          # Get all occurrences
          results.concat(lines.map(&:strip))
        end
      end
    end

    results.join(" ").strip
  end

  private

  def parse_format(json_str)
    return [] if json_str.blank?
    JSON.parse(json_str)
  rescue JSON::ParserError
    []
  end
end
