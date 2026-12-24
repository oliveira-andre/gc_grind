class AddInfiniteCycleToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :infinite_cycle, :boolean, null: false, default: false
  end
end
