class AddTimerSettingsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :quiz_timer_enabled, :boolean, default: false
    add_column :users, :time_per_question, :integer, default: 30
    add_column :users, :auto_next_delay, :integer, default: 5
  end
end
