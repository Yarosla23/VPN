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

ActiveRecord::Schema[7.2].define(version: 2026_06_08_000000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pgcrypto"
  enable_extension "plpgsql"

  create_table "audit_logs", force: :cascade do |t|
    t.bigint "user_id"
    t.string "auditable_type"
    t.bigint "auditable_id"
    t.string "action", null: false
    t.string "result", default: "success", null: false
    t.string "channel", default: "web", null: false
    t.string "ip_address"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable_type_and_auditable_id"
    t.index ["result"], name: "index_audit_logs_on_result"
    t.index ["user_id", "occurred_at"], name: "index_audit_logs_on_user_id_and_occurred_at"
    t.index ["user_id"], name: "index_audit_logs_on_user_id"
  end

  create_table "bot_commands", force: :cascade do |t|
    t.bigint "telegram_account_id"
    t.bigint "user_id"
    t.bigint "telegram_chat_id", null: false
    t.string "command_name", null: false
    t.string "status", default: "received", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "error_message"
    t.datetime "received_at", null: false
    t.datetime "processed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["command_name"], name: "index_bot_commands_on_command_name"
    t.index ["status"], name: "index_bot_commands_on_status"
    t.index ["telegram_account_id"], name: "index_bot_commands_on_telegram_account_id"
    t.index ["telegram_chat_id"], name: "index_bot_commands_on_telegram_chat_id"
    t.index ["user_id"], name: "index_bot_commands_on_user_id"
  end

  create_table "server_metrics", force: :cascade do |t|
    t.bigint "vpn_server_id", null: false
    t.decimal "cpu_usage", precision: 5, scale: 2, null: false
    t.integer "ram_used_mb", null: false
    t.integer "ram_total_mb", null: false
    t.integer "disk_used_mb", null: false
    t.integer "disk_total_mb", null: false
    t.bigint "network_rx_bytes", default: 0, null: false
    t.bigint "network_tx_bytes", default: 0, null: false
    t.decimal "load_average", precision: 5, scale: 2, null: false
    t.jsonb "raw", default: {}, null: false
    t.datetime "collected_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["vpn_server_id", "collected_at"], name: "index_server_metrics_on_vpn_server_id_and_collected_at"
    t.index ["vpn_server_id"], name: "index_server_metrics_on_vpn_server_id"
  end

  create_table "service_states", force: :cascade do |t|
    t.bigint "vpn_server_id", null: false
    t.string "service_name", null: false
    t.string "status", default: "unknown", null: false
    t.jsonb "details", default: {}, null: false
    t.datetime "checked_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status"], name: "index_service_states_on_status"
    t.index ["vpn_server_id", "service_name"], name: "index_service_states_on_vpn_server_id_and_service_name", unique: true
    t.index ["vpn_server_id"], name: "index_service_states_on_vpn_server_id"
  end

  create_table "telegram_accounts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "telegram_id", null: false
    t.string "username"
    t.string "first_name"
    t.string "last_name"
    t.boolean "active", default: true, null: false
    t.datetime "linked_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["telegram_id"], name: "index_telegram_accounts_on_telegram_id", unique: true
    t.index ["user_id"], name: "index_telegram_accounts_on_user_id", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "name", default: "", null: false
    t.boolean "active", default: true, null: false
    t.datetime "last_sign_in_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "vpn_bypass_rule_assignments", force: :cascade do |t|
    t.bigint "vpn_server_id", null: false
    t.bigint "vpn_bypass_rule_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["vpn_bypass_rule_id"], name: "index_vpn_bypass_rule_assignments_on_vpn_bypass_rule_id"
    t.index ["vpn_server_id", "vpn_bypass_rule_id"], name: "idx_on_vpn_server_id_vpn_bypass_rule_id_cc1ff0bce5", unique: true
    t.index ["vpn_server_id"], name: "index_vpn_bypass_rule_assignments_on_vpn_server_id"
  end

  create_table "vpn_bypass_rules", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.jsonb "domains", default: [], null: false
    t.jsonb "cidrs", default: [], null: false
    t.boolean "enabled", default: true, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["enabled"], name: "index_vpn_bypass_rules_on_enabled"
    t.index ["position"], name: "index_vpn_bypass_rules_on_position"
  end

  create_table "vpn_configs", force: :cascade do |t|
    t.uuid "uuid", default: -> { "gen_random_uuid()" }, null: false
    t.bigint "vpn_server_id", null: false
    t.bigint "user_id"
    t.string "name", null: false
    t.string "status", default: "draft", null: false
    t.string "public_key"
    t.text "encrypted_private_key"
    t.string "assigned_to_label"
    t.string "allowed_ips", null: false
    t.string "endpoint", null: false
    t.datetime "last_used_at"
    t.datetime "activated_at"
    t.datetime "disabled_at"
    t.datetime "revoked_at"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "vpn_type", default: "amneziawg", null: false
    t.index ["status"], name: "index_vpn_configs_on_status"
    t.index ["user_id"], name: "index_vpn_configs_on_user_id"
    t.index ["uuid"], name: "index_vpn_configs_on_uuid", unique: true
    t.index ["vpn_server_id"], name: "index_vpn_configs_on_vpn_server_id"
    t.index ["vpn_type"], name: "index_vpn_configs_on_vpn_type"
  end

  create_table "vpn_servers", force: :cascade do |t|
    t.string "name", null: false
    t.string "host", null: false
    t.integer "ssh_port", default: 22, null: false
    t.string "ssh_user", null: false
    t.string "vpn_type", default: "amneziawg", null: false
    t.string "status", default: "active", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "last_seen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "ssh_password"
    t.text "ssh_private_key"
    t.string "ssh_verify_host_key", default: "never", null: false
    t.string "command_wrapper", default: "/usr/local/sbin/andvpn-admin", null: false
    t.index ["host"], name: "index_vpn_servers_on_host", unique: true
    t.index ["status"], name: "index_vpn_servers_on_status"
  end

  add_foreign_key "audit_logs", "users"
  add_foreign_key "bot_commands", "telegram_accounts"
  add_foreign_key "bot_commands", "users"
  add_foreign_key "server_metrics", "vpn_servers"
  add_foreign_key "service_states", "vpn_servers"
  add_foreign_key "telegram_accounts", "users"
  add_foreign_key "vpn_bypass_rule_assignments", "vpn_bypass_rules"
  add_foreign_key "vpn_bypass_rule_assignments", "vpn_servers"
  add_foreign_key "vpn_configs", "users"
  add_foreign_key "vpn_configs", "vpn_servers"
end
