class AddNotificationSettingsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :notify_like, :boolean, default: true, null: false
    add_column :users, :notify_repost, :boolean, default: true, null: false
    add_column :users, :notify_reply, :boolean, default: true, null: false
    add_column :users, :notify_follow, :boolean, default: true, null: false
  end
end
