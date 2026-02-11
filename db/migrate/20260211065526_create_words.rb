class CreateWords < ActiveRecord::Migration[8.0]
  def change
    create_table :words do |t|
      t.string :word, null: false
      t.string :phonetic, default: ""
      t.string :meaning, default: ""
      t.text :note, default: ""
      t.integer :word_type, default: 0
      t.integer :star, default: 1
      t.integer :display_order, default: 0
      t.references :word_list, null: false, foreign_key: true

      t.timestamps
    end
    add_index :words, :star
    add_index :words, :word_type
    add_index :words, :display_order
  end
end
