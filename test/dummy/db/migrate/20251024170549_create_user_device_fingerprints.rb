class CreateUserDeviceFingerprints < ActiveRecord::Migration[8.1]
  def change
    create_table :user_device_fingerprints do |t|
      t.references :user, null: false, foreign_key: { to_table: :users }
      t.string :fingerprint_hash, null: false, limit: 64
      t.string :remember_token_digest, limit: 64
      t.datetime :remember_expires_at
      t.datetime :last_used_at
      t.string :request_user_agent, limit: 500
      t.string :request_ip, limit: 45

      t.timestamps
    end

    add_index :user_device_fingerprints, :fingerprint_hash
    add_index :user_device_fingerprints, :remember_token_digest, unique: true
    add_index :user_device_fingerprints, [:user_id, :remember_expires_at]
    add_index :user_device_fingerprints, :last_used_at
  end
end
