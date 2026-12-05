
class LikesController < ApplicationController
  before_action :authenticate_user!

  def create
    tweet = Tweet.find(params[:tweet_id])

    # 投稿者の投稿を閲覧できるか確認
    unless tweet.user.visible_to?(current_user)
      render json: {
        error: "この投稿を閲覧する権限がありません"
      }, status: :forbidden
      return
    end

    # いいねを登録
    like = tweet.likes.find_or_initialize_by(user: current_user)

    # 新しく登録されたいいねか確認
    is_new_like = like.new_record?

    like.save!

    # 自分の投稿へのいいねは通知しない
    if is_new_like &&
       tweet.user_id != current_user.id &&
       tweet.user.notify_like

      # 通知をデータベースに保存
      notification = Notification.create!(
        user: tweet.user,
        actor: current_user,
        tweet: tweet,
        notification_type: "like"
      )

      # 通知をリアルタイム配信
      ActionCable.server.broadcast(
        "notifications_#{tweet.user_id}",
        {
          id: notification.id,
          notification_type: "like",
          message: "#{current_user.name}さんがあなたの投稿にいいねしました",
          actor: {
            id: current_user.id,
            name: current_user.name
          },
          tweet_id: tweet.id,
          created_at: notification.created_at
        }
      )
    end

    render json: {
      likes_count: tweet.likes.count,
      liked: true
    }
  end

  def destroy
    tweet = Tweet.find(params[:tweet_id])

    # 投稿者の投稿を閲覧できるか確認
    unless tweet.user.visible_to?(current_user)
      render json: {
        error: "この投稿を閲覧する権限がありません"
      }, status: :forbidden
      return
    end

    # いいねを解除
    like = tweet.likes.find_by(user: current_user)
    like&.destroy

    render json: {
      likes_count: tweet.likes.count,
      liked: false
    }
  end
end
