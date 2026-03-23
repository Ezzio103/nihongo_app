class AddCustomQuizToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :use_custom_quiz, :boolean, default: false
    add_reference :users, :active_quiz_customization, foreign_key: { to_table: :quiz_customizations }
  end
end
