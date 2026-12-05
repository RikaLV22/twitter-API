
class NotificationChannel < ApplicationCable::Channel
  def subscribed
    reject unless current_user

    stream_from "notifications_#{current_user.id}"
  end

  def unsubscribed
    # チャンネル切断時の処理
  end
end
