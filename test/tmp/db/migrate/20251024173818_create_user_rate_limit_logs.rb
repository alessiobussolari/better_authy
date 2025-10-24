class CreateUserRateLimitLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :user_rate_limit_logs do |t|
      t.string :action, null: false, limit: 50
      t.string :identifier, null: false, limit: 255
      t.integer :attempts, default: 1, null: false
      t.datetime :expires_at, null: false

      t.timestamps
    end

    add_index :user_rate_limit_logs, [:action, :identifier], unique: true, name: 'index_user_rate_limit_logs_on_action_and_identifier'
    add_index :user_rate_limit_logs, :expires_at
  end
end
