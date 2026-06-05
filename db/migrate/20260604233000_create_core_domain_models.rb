# frozen_string_literal: true

class CreateCoreDomainModels < ActiveRecord::Migration[7.2]
  def change
    enable_extension "pgcrypto" unless extension_enabled?("pgcrypto")

    create_table :vpn_servers do |t|
      t.string :name, null: false
      t.string :host, null: false
      t.integer :ssh_port, null: false, default: 22
      t.string :ssh_user, null: false
      t.string :vpn_type, null: false, default: "amneziawg"
      t.string :status, null: false, default: "active"
      t.jsonb :metadata, null: false, default: {}
      t.datetime :last_seen_at

      t.timestamps
    end

    add_index :vpn_servers, :host, unique: true
    add_index :vpn_servers, :status

    create_table :vpn_configs do |t|
      t.uuid :uuid, null: false, default: -> { "gen_random_uuid()" }
      t.references :vpn_server, null: false, foreign_key: true
      t.references :user, foreign_key: true
      t.string :name, null: false
      t.string :status, null: false, default: "draft"
      t.string :public_key
      t.text :encrypted_private_key
      t.string :assigned_to_label
      t.string :allowed_ips, null: false
      t.string :endpoint, null: false
      t.datetime :last_used_at
      t.datetime :activated_at
      t.datetime :disabled_at
      t.datetime :revoked_at
      t.jsonb :metadata, null: false, default: {}

      t.timestamps
    end

    add_index :vpn_configs, :uuid, unique: true
    add_index :vpn_configs, :status

    create_table :server_metrics do |t|
      t.references :vpn_server, null: false, foreign_key: true
      t.decimal :cpu_usage, precision: 5, scale: 2, null: false
      t.integer :ram_used_mb, null: false
      t.integer :ram_total_mb, null: false
      t.integer :disk_used_mb, null: false
      t.integer :disk_total_mb, null: false
      t.bigint :network_rx_bytes, null: false, default: 0
      t.bigint :network_tx_bytes, null: false, default: 0
      t.decimal :load_average, precision: 5, scale: 2, null: false
      t.jsonb :raw, null: false, default: {}
      t.datetime :collected_at, null: false

      t.timestamps
    end

    add_index :server_metrics, [:vpn_server_id, :collected_at]

    create_table :service_states do |t|
      t.references :vpn_server, null: false, foreign_key: true
      t.string :service_name, null: false
      t.string :status, null: false, default: "unknown"
      t.jsonb :details, null: false, default: {}
      t.datetime :checked_at, null: false

      t.timestamps
    end

    add_index :service_states, [:vpn_server_id, :service_name], unique: true
    add_index :service_states, :status

    create_table :telegram_accounts do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.bigint :telegram_id, null: false
      t.string :username
      t.string :first_name
      t.string :last_name
      t.boolean :active, null: false, default: true
      t.datetime :linked_at, null: false

      t.timestamps
    end
    add_index :telegram_accounts, :telegram_id, unique: true

    create_table :audit_logs do |t|
      t.references :user, foreign_key: true
      t.string :auditable_type
      t.bigint :auditable_id
      t.string :action, null: false
      t.string :result, null: false, default: "success"
      t.string :channel, null: false, default: "web"
      t.string :ip_address
      t.jsonb :metadata, null: false, default: {}
      t.datetime :occurred_at, null: false

      t.timestamps
    end

    add_index :audit_logs, [:auditable_type, :auditable_id]
    add_index :audit_logs, [:user_id, :occurred_at]
    add_index :audit_logs, :result

    create_table :bot_commands do |t|
      t.references :telegram_account, foreign_key: true
      t.references :user, foreign_key: true
      t.bigint :telegram_chat_id, null: false
      t.string :command_name, null: false
      t.string :status, null: false, default: "received"
      t.jsonb :payload, null: false, default: {}
      t.string :error_message
      t.datetime :received_at, null: false
      t.datetime :processed_at

      t.timestamps
    end

    add_index :bot_commands, :command_name
    add_index :bot_commands, :status
    add_index :bot_commands, :telegram_chat_id
  end
end
