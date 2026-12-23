class CreateCharactersAndPieces < ActiveRecord::Migration[8.1]
  def change
    create_table :characters do |t|
      t.string :name, null: false
      t.integer :position, null: false
      t.integer :power_k, null: false, default: 0
      t.string :dungeons_done, array: true, null: false, default: []
      t.string :tier, null: false, default: "falta"
      t.boolean :infinito_3, null: false, default: false
      t.integer :frag_infinito
      t.boolean :cristais_missoes, null: false, default: false
      t.string :titles, array: true, null: false, default: []
      t.timestamps
    end
    add_index :characters, :name, unique: true

    create_table :pieces do |t|
      t.references :character, null: false, foreign_key: true, index: false
      t.string :kind, null: false
      t.boolean :owned, null: false, default: false
      t.string :props, array: true, null: false, default: []
      t.timestamps
    end
    add_index :pieces, %i[ character_id kind ], unique: true
  end
end
