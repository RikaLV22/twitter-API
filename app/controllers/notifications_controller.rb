
class NotificationsController < ApplicationController
  before_action :authenticate_user!

  # 通知一覧
  def index
    notifications = current_user.notifications
                                .includes(:actor, :tweet)
                                .order(created_at: :desc)

    render json: notifications.map { |notification|
      {
        id: notification.id,
        notification_type: notification.notification_type,
        read: notification.read,
        created_at: notification.created_at,

        message: notification_message(notification),

        actor: {
          id: notification.actor.id,
          name: notification.actor.name,
          username: notification.actor.username
        },

        tweet_id: notification.tweet_id
      }
    }
  end

  # 通知を既読にする
  def read
    notification = current_user.notifications.find_by(
      id: params[:id]
    )

    unless notification
      render json: {
        error: "通知が見つかりません"
      }, status: :not_found
      return
    end

    notification.update!(read: true)

    render json: {
      message: "通知を既読にしました",
      id: notification.id,
      read: notification.read
    }
  end

  # 通知を削除
  def destroy
    notification = current_user.notifications.find_by(
      id: params[:id]
    )

    unless notification
      render json: {
        error: "通知が見つかりません"
      }, status: :not_found
      return
    end

    notification.destroy!

    render json: {
      message: "通知を削除しました"
    }
  end

  private

  # 通知タイプに応じたメッセージを返す
  def notification_message(notification)
    actor_name = notification.actor.name

    case notification.notification_type
    when "like"
      "#{actor_name}さんがあなたの投稿にいいねしました"

    when "repost"
      "#{actor_name}さんがあなたの投稿をリポストしました"

    when "reply"
      "#{actor_name}さんがあなたの投稿に返信しました"

    when "follow"
      "#{actor_name}さんにフォローされました"

    when "follow_request"
      "#{actor_name}さんからフォロー申請が届きました"

    when "follow_accepted"
      "#{actor_name}さんがフォロー申請を承認しました"

    else
      "新しい通知があります"
    end
  end
end
