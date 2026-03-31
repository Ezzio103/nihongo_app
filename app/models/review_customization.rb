class ReviewCustomization < ApplicationRecord
  belongs_to :user
  has_many :users_using, class_name: 'User', foreign_key: 'active_review_customization_id', dependent: :nullify

  validates :name, presence: true, uniqueness: { scope: :user_id }
  validates :column_count, presence: true, numericality: { only_integer: true, greater_than: 0, less_than_or_equal: 10 }

  # Format: columns_format stores a JSON array of column configurations
  # Each column config is a hash with:
  # {
  #   name: "Column Name",
  #   rules: [{ source_field: "note", marker: "🇻🇳", index: 1, include_marker: false }, ...],
  #   keyboard_shortcut: "1"  # optional keyboard shortcut (1-9)
  # }

  def columns
    parse_columns(columns_format)
  end

  def columns=(column_configs)
    self.columns_format = column_configs.to_json
  end

  # Extract text from word based on column rules
  # word_data: hash with keys :word, :phonetic, :meaning, :note
  # column_config: hash with :rules array
  # Returns combined text from all matching rules
  def extract_column_text(word_data, column_config)
    rules = column_config['rules'] || column_config[:rules] || []
    return "" if rules.blank?

    results = []
    rules.each do |rule|
      source_field = rule['source_field'] || rule[:source_field] || 'note'
      marker = (rule['marker'] || rule[:marker]).to_s
      index = (rule['index'] || rule[:index]).to_i
      include_marker = rule['include_marker'] == true || rule[:include_marker] == true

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

  def parse_columns(json_str)
    return [] if json_str.blank?
    JSON.parse(json_str)
  rescue JSON::ParserError
    []
  end
end
