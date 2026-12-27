# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_27_010000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "characters", force: :cascade do |t|
    t.string "name", null: false
    t.integer "position", null: false
    t.integer "power_k", default: 0, null: false
    t.string "dungeons_done", default: [], null: false, array: true
    t.string "tier", default: "falta", null: false
    t.boolean "infinito_3", default: false, null: false
    t.integer "frag_infinito"
    t.boolean "cristais_missoes", default: false, null: false
    t.string "titles", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "infinite_cycle", default: false, null: false
    t.bigint "profile_id", null: false
    t.index ["profile_id", "name"], name: "index_characters_on_profile_id_and_name", unique: true
  end

  create_table "pieces", force: :cascade do |t|
    t.bigint "character_id", null: false
    t.string "kind", null: false
    t.boolean "owned", default: false, null: false
    t.string "props", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["character_id", "kind"], name: "index_pieces_on_character_id_and_kind", unique: true
  end

  create_table "profiles", force: :cascade do |t|
    t.string "username", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["username"], name: "index_profiles_on_username", unique: true
    t.check_constraint "username::text = lower(username::text)", name: "profiles_username_lower_case"
  end

  add_foreign_key "characters", "profiles"
  add_foreign_key "pieces", "characters"
end
