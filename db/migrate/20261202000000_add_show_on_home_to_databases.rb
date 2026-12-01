class AddShowOnHomeToDatabases < ActiveRecord::Migration[8.0]
  def change
    add_column :databases, :show_on_home, :boolean, default: false, null: false
  end
end
