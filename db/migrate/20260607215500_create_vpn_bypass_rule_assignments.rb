class CreateVpnBypassRuleAssignments < ActiveRecord::Migration[7.2]
  def change
    create_table :vpn_bypass_rule_assignments do |t|
      t.references :vpn_server, null: false, foreign_key: true
      t.references :vpn_bypass_rule, null: false, foreign_key: true

      t.timestamps
    end

    add_index :vpn_bypass_rule_assignments,
              [ :vpn_server_id, :vpn_bypass_rule_id ],
              unique: true

    reversible do |dir|
      dir.up { assign_existing_rules_to_existing_servers }
    end
  end

  private

  def assign_existing_rules_to_existing_servers
    now = quote(Time.current)

    execute <<~SQL.squish
      INSERT INTO vpn_bypass_rule_assignments
        (vpn_server_id, vpn_bypass_rule_id, created_at, updated_at)
      SELECT vpn_servers.id, vpn_bypass_rules.id, #{now}, #{now}
      FROM vpn_servers
      CROSS JOIN vpn_bypass_rules
      ON CONFLICT DO NOTHING
    SQL
  end
end
