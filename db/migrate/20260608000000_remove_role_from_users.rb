class RemoveRoleFromUsers < ActiveRecord::Migration[7.2]
  def up
    remove_index :users, :role if index_exists?(:users, :role)
    remove_column :users, :role if column_exists?(:users, :role)
  end

  def down
    return if column_exists?(:users, :role)

    add_column :users, :role, :integer, null: false, default: 2
    add_index :users, :role
  end
end
