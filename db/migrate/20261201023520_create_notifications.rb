
class CreateNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :notifications do |t|
      t.references :user, null: false, foreign_key: true
      t.references :actor, null: false, foreign_key: { to_table: :users }
      t.references :tweet, null: true, foreign_key: true

      t.string :notification_type, null: false
      t.boolean :read, null: false, default: false

      t.timestamps
    end
  end
end
