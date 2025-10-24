class CreateUserPasswordlessChallenges < ActiveRecord::Migration[8.1]
  def change
    create_table :user_passwordless_challenges do |t|
      t.references :user, null: false, foreign_key: { to_table: :users }
      t.string :token_digest, null: false, limit: 64
      t.string :delivery_method, null: false, limit: 10 # 'email' or 'sms'
      t.datetime :expires_at, null: false
      t.datetime :verified_at
      t.string :request_ip, limit: 45
      t.string :request_user_agent, limit: 500

      t.timestamps
    end

    add_index :user_passwordless_challenges, :token_digest, unique: true
    add_index :user_passwordless_challenges, :expires_at
    add_index :user_passwordless_challenges, [:user_id, :verified_at]
  end
end
