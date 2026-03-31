class AddCustomReviewToUsers < ActiveRecord::Migration[8.0]
  def change
    add_reference :users, :active_review_customization, foreign_key: { to_table: :review_customizations }
    add_column :users, :use_custom_review, :boolean, default: false
  end
end
