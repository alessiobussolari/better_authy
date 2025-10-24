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

ActiveRecord::Schema[8.1].define(version: 2025_10_24_170550) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "user_device_fingerprints", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "fingerprint_hash", limit: 64, null: false
    t.datetime "last_used_at"
    t.datetime "remember_expires_at"
    t.string "remember_token_digest", limit: 64
    t.string "request_ip", limit: 45
    t.string "request_user_agent", limit: 500
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["fingerprint_hash"], name: "index_user_device_fingerprints_on_fingerprint_hash"
    t.index ["last_used_at"], name: "index_user_device_fingerprints_on_last_used_at"
    t.index ["remember_token_digest"], name: "index_user_device_fingerprints_on_remember_token_digest", unique: true
    t.index ["user_id", "remember_expires_at"], name: "idx_on_user_id_remember_expires_at_392d954839"
    t.index ["user_id"], name: "index_user_device_fingerprints_on_user_id"
  end

  create_table "user_otp_recovery_codes", force: :cascade do |t|
    t.string "code_digest", limit: 60, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "used_at"
    t.bigint "user_id", null: false
    t.index ["code_digest"], name: "index_user_otp_recovery_codes_on_code_digest", unique: true
    t.index ["user_id", "used_at"], name: "index_user_otp_recovery_codes_on_user_id_and_used_at"
    t.index ["user_id"], name: "index_user_otp_recovery_codes_on_user_id"
  end

  create_table "user_otp_settings", force: :cascade do |t|
    t.integer "backup_codes_count", default: 10
    t.integer "counter", default: 0
    t.datetime "created_at", null: false
    t.datetime "enabled_at"
    t.string "encrypted_secret"
    t.string "encrypted_secret_iv"
    t.datetime "last_used_at"
    t.string "otp_type", limit: 10, default: "totp", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_user_otp_settings_on_user_id", unique: true
  end

  create_table "user_passwordless_challenges", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "delivery_method", limit: 10, null: false
    t.datetime "expires_at", null: false
    t.string "request_ip", limit: 45
    t.string "request_user_agent", limit: 500
    t.string "token_digest", limit: 64, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.datetime "verified_at"
    t.index ["expires_at"], name: "index_user_passwordless_challenges_on_expires_at"
    t.index ["token_digest"], name: "index_user_passwordless_challenges_on_token_digest", unique: true
    t.index ["user_id", "verified_at"], name: "index_user_passwordless_challenges_on_user_id_and_verified_at"
    t.index ["user_id"], name: "index_user_passwordless_challenges_on_user_id"
  end

  create_table "user_rate_limit_logs", force: :cascade do |t|
    t.string "action", limit: 50, null: false
    t.integer "attempts", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "identifier", limit: 255, null: false
    t.datetime "updated_at", null: false
    t.index ["action", "identifier"], name: "index_user_rate_limit_logs_on_action_and_identifier", unique: true
    t.index ["expires_at"], name: "index_user_rate_limit_logs_on_expires_at"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.datetime "email_verified_at"
    t.datetime "last_sign_in_at"
    t.string "last_sign_in_ip", limit: 45
    t.datetime "locked_at"
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "suspended_at"
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["locked_at"], name: "index_users_on_locked_at"
    t.index ["suspended_at"], name: "index_users_on_suspended_at"
  end

  add_foreign_key "user_device_fingerprints", "users"
  add_foreign_key "user_otp_recovery_codes", "users"
  add_foreign_key "user_otp_settings", "users"
  add_foreign_key "user_passwordless_challenges", "users"
end
