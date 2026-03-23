class QuizCustomization < ApplicationRecord
  belongs_to :user
  has_many :users_using, class_name: 'User', foreign_key: 'active_quiz_customization_id', dependent: :nullify

  validates :name, presence: true, uniqueness: { scope: :user_id }

  # Format fields store JSON arrays of extraction rules
  # Each rule is a hash with: { source_field: "note", marker: "🇻🇳", index: 2, include_marker: false }
  # source_field: which field to extract from (word, phonetic, meaning, note)
  # marker: the text/character to search for (empty = get all content)
  # index: which occurrence to use (1-based, 0 = all)
  # include_marker: whether to include the marker characters in the result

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

  # Extract text from word based on rules
  # word_data: hash with keys :word, :phonetic, :meaning, :note
  # Returns combined text from all matching rules
  def extract_text(word_data, rules)
    return "" if rules.blank?

    results = []
    rules.each do |rule|
      source_field = rule['source_field'] || 'note'
      marker = rule['marker'].to_s
      index = rule['index'].to_i
      include_marker = rule['include_marker'] == true

      # Get content from the specified field
      content = word_data[source_field.to_sym].to_s
      next if content.blank?

      if marker.blank?
        # No marker: return all content from the field
        results << content.strip
      else
        # Find all lines containing the marker
        lines = content.split("\n").select { |line| line.include?(marker) }

        if lines.any?
          selected_lines = []
          if index > 0 && index <= lines.length
            # Get specific occurrence (1-based index)
            selected_lines << lines[index - 1]
          elsif index == 0
            # Get all occurrences
            selected_lines.concat(lines)
          end

          # Process lines to optionally remove marker
          selected_lines.each do |line|
            if include_marker
              results << line.strip
            else
              # Remove the marker from the line
              results << line.gsub(marker, '').strip
            end
          end
        end
      end
    end

    results.join("\n").strip
  end

  private

  def parse_format(json_str)
    return [] if json_str.blank?
    JSON.parse(json_str)
  rescue JSON::ParserError
    []
  end
end
