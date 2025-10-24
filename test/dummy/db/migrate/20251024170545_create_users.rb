class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.datetime :email_verified_at
      t.datetime :last_sign_in_at
      t.string :last_sign_in_ip, limit: 45  # IPv6 max length
      t.integer :sign_in_count, default: 0, null: false
      t.datetime :suspended_at
      t.datetime :locked_at

      t.timestamps
    end

    add_index :users, :email, unique: true
    add_index :users, :suspended_at
    add_index :users, :locked_at
  end
end
