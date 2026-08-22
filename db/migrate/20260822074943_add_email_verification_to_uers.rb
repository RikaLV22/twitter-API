class AddEmailVerificationToUers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :email_verified, :boolean, default: false, null: false
    add_column :users, :verification_token, :string
    add_column :users, :verification_token_expires_at, :datetime
    add_index :users, :verification_token, unique: true
  end
end
