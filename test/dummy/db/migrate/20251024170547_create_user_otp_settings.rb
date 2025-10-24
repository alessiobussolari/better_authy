class CreateUserOtpSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :user_otp_settings do |t|
      t.references :user, null: false, foreign_key: { to_table: :users }, index: { unique: true }
      t.string :encrypted_secret
      t.string :encrypted_secret_iv
      t.string :otp_type, null: false, default: 'totp', limit: 10
      t.integer :counter, default: 0
      t.datetime :enabled_at
      t.datetime :last_used_at
      t.integer :backup_codes_count, default: 10

      t.timestamps
    end
  end
end
