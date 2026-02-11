class CreateUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :username, null: false
      t.text :general_note, default: ""
      t.integer :quiz_mode, default: 0

      t.timestamps
    end
    add_index :users, :email, unique: true
  end
end
