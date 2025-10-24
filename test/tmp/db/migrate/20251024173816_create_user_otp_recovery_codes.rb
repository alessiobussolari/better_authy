class CreateUserOtpRecoveryCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :user_otp_recovery_codes do |t|
      t.references :user, null: false, foreign_key: { to_table: :users }
      t.string :code_digest, null: false, limit: 60
      t.datetime :used_at

      t.timestamps
    end

    add_index :user_otp_recovery_codes, :code_digest, unique: true
    add_index :user_otp_recovery_codes, [:user_id, :used_at]
  end
end
