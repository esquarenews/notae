class AddUse24HourClockToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :use_24_hour_clock, :boolean, default: true, null: false
  end
end
