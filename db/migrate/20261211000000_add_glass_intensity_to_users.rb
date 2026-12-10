class AddGlassIntensityToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :glass_intensity, :integer, default: 55, null: false
  end
end
