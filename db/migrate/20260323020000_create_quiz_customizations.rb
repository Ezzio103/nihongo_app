class CreateQuizCustomizations < ActiveRecord::Migration[8.0]
  def change
    create_table :quiz_customizations do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.text :question_format, default: "[]"  # JSON array of extraction rules
      t.text :answer_format, default: "[]"    # JSON array of extraction rules
      t.text :explanation_format, default: "[]"  # JSON array of extraction rules

      t.timestamps
    end

    add_index :quiz_customizations, [:user_id, :name], unique: true
  end
end
