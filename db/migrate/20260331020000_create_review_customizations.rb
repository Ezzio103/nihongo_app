class CreateReviewCustomizations < ActiveRecord::Migration[8.0]
  def change
    create_table :review_customizations do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :column_count, default: 3, null: false
      t.text :columns_format, default: "[]"  # JSON array of column configurations

      t.timestamps
    end

    add_index :review_customizations, [:user_id, :name], unique: true
  end
end
