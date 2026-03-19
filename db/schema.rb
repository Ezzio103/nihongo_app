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

ActiveRecord::Schema[8.0].define(version: 2026_03_19_085200) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "custom_prompts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.text "prompt_template", null: false
    t.integer "position", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "position"], name: "index_custom_prompts_on_user_id_and_position"
    t.index ["user_id"], name: "index_custom_prompts_on_user_id"
  end

  create_table "user_api_keys", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.string "api_key", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_user_api_keys_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_user_api_keys_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "username", null: false
    t.text "general_note", default: ""
    t.integer "quiz_mode", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "quiz_timer_enabled", default: false
    t.integer "time_per_question", default: 30
    t.integer "auto_next_delay", default: 5
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  create_table "word_lists", force: :cascade do |t|
    t.string "name", null: false
    t.text "description", default: ""
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_word_lists_on_user_id"
  end

  create_table "words", force: :cascade do |t|
    t.string "word", null: false
    t.string "phonetic", default: ""
    t.string "meaning", default: ""
    t.text "note", default: ""
    t.integer "word_type", default: 0
    t.integer "star", default: 1
    t.integer "display_order", default: 0
    t.bigint "word_list_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["display_order"], name: "index_words_on_display_order"
    t.index ["star"], name: "index_words_on_star"
    t.index ["word_list_id"], name: "index_words_on_word_list_id"
    t.index ["word_type"], name: "index_words_on_word_type"
  end

  add_foreign_key "custom_prompts", "users"
  add_foreign_key "user_api_keys", "users"
  add_foreign_key "word_lists", "users"
  add_foreign_key "words", "word_lists"
end
