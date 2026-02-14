class CreateCustomPrompts < ActiveRecord::Migration[8.0]
  def change
    create_table :custom_prompts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false        # Button label (e.g. "Phân tích Kanji")
      t.text :prompt_template, null: false # Prompt text with {word}, {phonetic}, {meaning} placeholders
      t.integer :position, default: 0     # Display order

      t.timestamps
    end

    add_index :custom_prompts, [:user_id, :position]
  end
end
