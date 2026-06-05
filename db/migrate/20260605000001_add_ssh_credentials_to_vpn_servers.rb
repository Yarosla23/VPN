# frozen_string_literal: true

class AddSshCredentialsToVpnServers < ActiveRecord::Migration[7.2]
  def change
    add_column :vpn_servers, :ssh_password, :text
    add_column :vpn_servers, :ssh_private_key, :text
    add_column :vpn_servers, :ssh_verify_host_key, :string, null: false, default: "never"
    add_column :vpn_servers, :command_wrapper, :string, null: false, default: "/usr/local/sbin/andvpn-admin"
  end
end
