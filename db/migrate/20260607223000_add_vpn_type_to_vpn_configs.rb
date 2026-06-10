class AddVpnTypeToVpnConfigs < ActiveRecord::Migration[7.2]
  def change
    add_column :vpn_configs, :vpn_type, :string, null: false, default: "amneziawg"
    add_index :vpn_configs, :vpn_type

    reversible do |dir|
      dir.up do
        execute <<~SQL.squish
          UPDATE vpn_configs
          SET vpn_type = vpn_servers.vpn_type
          FROM vpn_servers
          WHERE vpn_configs.vpn_server_id = vpn_servers.id
        SQL
      end
    end
  end
end
