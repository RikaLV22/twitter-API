
class RetweetsController < ApplicationController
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

    # リポストを登録
    retweet = Retweet.find_or_initialize_by(
      user_id: current_user.id,
      tweet_id: tweet.id
    )

    # 新しいリポストか確認
    is_new_retweet = retweet.new_record?

    # コメントが入力されている場合は保存
    retweet.comment = params[:comment] if params[:comment].present?

    retweet.save!

    # タイムラインに通知
    ActionCable.server.broadcast(
      "timeline",
      {
        type: "new_retweet"
      }
    )

    # 自分の投稿へのリポストは通知しない
    if is_new_retweet &&
       tweet.user_id != current_user.id &&
       tweet.user.notify_repost

      # 通知をデータベースに保存
      notification = Notification.create!(
        user: tweet.user,
        actor: current_user,
        tweet: tweet,
        notification_type: "repost"
      )

      # 通知をリアルタイム配信
      ActionCable.server.broadcast(
        "notifications_#{tweet.user_id}",
        {
          id: notification.id,
          notification_type: "repost",
          message: "#{current_user.name}さんがあなたの投稿をリポストしました",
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
      retweets_count: tweet.retweets.count,
      retweeted: true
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

    # リポストを解除
    retweet = Retweet.find_by(
      user_id: current_user.id,
      tweet_id: tweet.id
    )

    retweet&.destroy

    render json: {
      retweets_count: tweet.retweets.count,
      retweeted: false
    }
  end
end
