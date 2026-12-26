# Characters now belong to a profile, and every character that already exists goes to the player's own. Nothing else
# about them changes: not their order, their progress or their pieces.
class CreateProfiles < ActiveRecord::Migration[8.1]
  OWNER = "b1gb0ss".freeze

  def up
    create_table :profiles do |t|
      t.string :username, null: false
      t.timestamps
      t.index :username, unique: true
      t.check_constraint "username = lower(username)", name: "profiles_username_lower_case"
    end

    add_reference :characters, :profile, foreign_key: true, index: false

    if select_value("SELECT 1 FROM characters LIMIT 1")
      owner = select_value(<<~SQL)
        INSERT INTO profiles (username, created_at, updated_at) VALUES (#{quote(OWNER)}, now(), now()) RETURNING id
      SQL
      execute "UPDATE characters SET profile_id = #{Integer(owner)}"
    end

    change_column_null :characters, :profile_id, false
    remove_index :characters, :name, unique: true
    add_index :characters, %i[ profile_id name ], unique: true
  end

  # Going back means one board for everybody again, which two profiles with characters of the same name cannot share.
  def down
    raise ActiveRecord::IrreversibleMigration, "more than one profile has characters" if
      select_value("SELECT count(DISTINCT profile_id) FROM characters").to_i > 1

    remove_index :characters, %i[ profile_id name ], unique: true
    add_index :characters, :name, unique: true
    remove_reference :characters, :profile, foreign_key: true, index: false
    drop_table :profiles
  end
end
