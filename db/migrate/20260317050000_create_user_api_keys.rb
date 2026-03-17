class CreateUserApiKeys < ActiveRecord::Migration[8.0]
  def change
    create_table :user_api_keys do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :api_key, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end

    add_index :user_api_keys, [:user_id, :name], unique: true
  end
end
