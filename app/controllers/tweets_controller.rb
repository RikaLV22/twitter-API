
class TweetsController < ApplicationController
  before_action :authenticate_user!, only: [
    :create,
    :destroy,
    :liked_by_user,
    :reply,
    :replies,
    :retweets
  ]

  # タイムライン
  def index
    tweets = Tweet.where(parent_tweet_id: nil)
                  .includes(
                    :user,
                    likes: :user,
                    retweets: :user,
                    replies: :user
                  )

    timeline_items = []

    tweets.each do |tweet|
      # 投稿者の投稿を閲覧できない場合はスキップ
      next unless tweet.user.visible_to?(current_user)

      timeline_items << {
        timeline_id: "tweet-#{tweet.id}",

        tweet: {
          id: tweet.id,
          body: tweet.body,
          created_at: tweet.created_at,
          user: user_json(tweet.user),

          likes_count: tweet.likes.count,

          liked: current_user ?
            tweet.likes.exists?(user: current_user) :
            false,

          # 非公開アカウントのユーザーも表示する
          liked_users: tweet.likes.filter_map { |like|
            next unless like.user && like.user.deleted_at.nil?

            {
              id: like.user.id,
              name: like.user.name,
              username: like.user.username,
              created_at: like.created_at
            }
          },

          retweets_count: tweet.retweets.count,

          retweeted: current_user ?
            tweet.retweets.exists?(user: current_user) :
            false,

          # 非公開アカウントのユーザーも表示する
          retweeted_users: tweet.retweets.filter_map { |retweet|
            next unless retweet.user && retweet.user.deleted_at.nil?

            {
              id: retweet.user.id,
              name: retweet.user.name,
              username: retweet.user.username,
              created_at: retweet.created_at
            }
          },

          replies_count: tweet.replies.count
        },

        retweeted_by: nil,

        timeline_created_at: tweet.created_at
      }

      # リポストもタイムラインに表示する
      tweet.retweets.each do |retweet|
        # リポストしたユーザーが非公開でも表示する
        next unless retweet.user && retweet.user.deleted_at.nil?

        timeline_items << {
          timeline_id: "retweet-#{retweet.id}",

          tweet: {
            id: tweet.id,
            body: tweet.body,
            created_at: tweet.created_at,
            user: user_json(tweet.user),

            likes_count: tweet.likes.count,

            liked: current_user ?
              tweet.likes.exists?(user: current_user) :
              false,

            liked_users: tweet.likes.filter_map { |like|
              next unless like.user && like.user.deleted_at.nil?

              {
                id: like.user.id,
                name: like.user.name,
                username: like.user.username,
                created_at: like.created_at
              }
            },

            retweets_count: tweet.retweets.count,

            retweeted: current_user ?
              tweet.retweets.exists?(user: current_user) :
              false,

            retweeted_users: tweet.retweets.filter_map { |item|
              next unless item.user && item.user.deleted_at.nil?

              {
                id: item.user.id,
                name: item.user.name,
                username: item.user.username,
                created_at: item.created_at
              }
            },

            replies_count: tweet.replies.count
          },

          retweeted_by: {
            id: retweet.user.id,
            name: retweet.user.name,
            username: retweet.user.username,
            created_at: retweet.created_at
          },

          timeline_created_at: retweet.created_at
        }
      end
    end

    timeline_items.sort_by! do |item|
      item[:timeline_created_at]
    end

    timeline_items.reverse!

    render json: timeline_items.map { |item|
      {
        timeline_id: item[:timeline_id],
        tweet: item[:tweet],
        retweeted_by: item[:retweeted_by],
        created_at: item[:timeline_created_at]
      }
    }
  end

  # ユーザーがいいねした投稿一覧
  def liked_by_user
    user = User.find_by(id: params[:user_id])

    unless user
      render json: {
        error: "ユーザーが見つかりません"
      }, status: :not_found

      return
    end

    unless user.visible_to?(current_user)
      render json: {
        error: "このユーザーの投稿を閲覧する権限がありません"
      }, status: :forbidden

      return
    end

    tweets = Tweet.joins(:likes)
                  .where(likes: { user_id: user.id })
                  .includes(
                    :user,
                    likes: :user,
                    retweets: :user,
                    replies: :user
                  )
                  .order(created_at: :desc)

    visible_tweets = tweets.select { |tweet|
      tweet.user.visible_to?(current_user)
    }

    render json: visible_tweets.map { |tweet|
      {
        id: tweet.id,
        body: tweet.body,
        created_at: tweet.created_at,

        user: user_json(tweet.user),

        likes_count: tweet.likes.count,

        liked: tweet.likes.exists?(user: current_user),

        liked_users: tweet.likes.filter_map { |like|
          next unless like.user && like.user.deleted_at.nil?

          {
            id: like.user.id,
            name: like.user.name,
            username: like.user.username,
            created_at: like.created_at
          }
        },

        retweets_count: tweet.retweets.count,

        retweeted: tweet.retweets.exists?(user: current_user),

        retweeted_users: tweet.retweets.filter_map { |retweet|
          next unless retweet.user && retweet.user.deleted_at.nil?

          {
            id: retweet.user.id,
            name: retweet.user.name,
            username: retweet.user.username,
            created_at: retweet.created_at
          }
        },

        replies_count: tweet.replies.count
      }
    }
  end

# ユーザーの返信一覧
def replies
  user = User.find_by(id: params[:user_id])

  unless user
    render json: { error: "ユーザーが見つかりません" },
           status: :not_found
    return
  end

  unless user.visible_to?(current_user)
    render json: { error: "このユーザーの投稿を閲覧する権限がありません" },
           status: :forbidden
    return
  end

  tweets = Tweet.where(user_id: user.id)
                .where.not(parent_tweet_id: nil)
                .includes(
                  :user,
                  likes: :user,
                  retweets: :user,
                  replies: :user
                )
                .order(created_at: :desc)

  render json: tweets.map { |tweet|
    {
      id: tweet.id,
      body: tweet.body,
      created_at: tweet.created_at,
      user: user_json(tweet.user),
      likes_count: tweet.likes.count,
      liked: tweet.likes.exists?(user: current_user),
      liked_users: tweet.likes.filter_map { |like|
        next unless like.user && like.user.deleted_at.nil?

        {
          id: like.user.id,
          name: like.user.name,
          username: like.user.username,
          created_at: like.created_at
        }
      },
      retweets_count: tweet.retweets.count,
      retweeted: tweet.retweets.exists?(user: current_user),
      retweeted_users: tweet.retweets.filter_map { |retweet|
        next unless retweet.user && retweet.user.deleted_at.nil?

        {
          id: retweet.user.id,
          name: retweet.user.name,
          username: retweet.user.username,
          created_at: retweet.created_at
        }
      },
      replies_count: tweet.replies.count
    }
  }
end

# ユーザーのリポスト一覧
def retweets
  user = User.find_by(id: params[:user_id])

  unless user
    render json: { error: "ユーザーが見つかりません" },
           status: :not_found
    return
  end

  unless user.visible_to?(current_user)
    render json: { error: "このユーザーの投稿を閲覧する権限がありません" },
           status: :forbidden
    return
  end

  retweets = Retweet.where(user_id: user.id)
                    .includes(
                      tweet: [
                        :user,
                        { likes: :user },
                        { retweets: :user },
                        { replies: :user }
                      ]
                    )
                    .order(created_at: :desc)

  visible_retweets = retweets.select { |retweet|
    retweet.tweet &&
    retweet.tweet.user &&
    retweet.tweet.user.visible_to?(current_user)
  }

  render json: visible_retweets.map { |retweet|
    tweet = retweet.tweet

    {
      id: tweet.id,
      body: tweet.body,
      created_at: tweet.created_at,
      user: user_json(tweet.user),
      likes_count: tweet.likes.count,
      liked: tweet.likes.exists?(user: current_user),
      liked_users: tweet.likes.filter_map { |like|
        next unless like.user && like.user.deleted_at.nil?

        {
          id: like.user.id,
          name: like.user.name,
          username: like.user.username,
          created_at: like.created_at
        }
      },
      retweets_count: tweet.retweets.count,
      retweeted: tweet.retweets.exists?(user: current_user),
      retweeted_users: tweet.retweets.filter_map { |item|
        next unless item.user && item.user.deleted_at.nil?

        {
          id: item.user.id,
          name: item.user.name,
          username: item.user.username,
          created_at: item.created_at
        }
      },
      replies_count: tweet.replies.count,
      retweeted_at: retweet.created_at
    }
  }
end
  # 投稿詳細
  def show
    tweet = Tweet.includes(
      :user,
      likes: :user,
      retweets: :user,
      replies: [
        :user,
        likes: :user,
        retweets: :user
      ]
    ).find(params[:id])

    unless tweet.user.visible_to?(current_user)
      render json: {
        error: "この投稿を閲覧する権限がありません"
      }, status: :forbidden

      return
    end

    visible_replies = tweet.replies.select { |reply|
      reply.user && reply.user.deleted_at.nil?
    }

    render json: {
      id: tweet.id,
      body: tweet.body,
      created_at: tweet.created_at,

      user: user_json(tweet.user),

      likes_count: tweet.likes.count,

      liked: current_user ?
        tweet.likes.exists?(user: current_user) :
        false,

      retweets_count: tweet.retweets.count,

      retweeted: current_user ?
        tweet.retweets.exists?(user: current_user) :
        false,

      replies_count: tweet.replies.count,

      replies: visible_replies.map { |reply|
        {
          id: reply.id,
          body: reply.body,
          created_at: reply.created_at,

          user: user_json(reply.user),

          likes_count: reply.likes.count,

          liked: current_user ?
            reply.likes.exists?(user: current_user) :
            false,

          liked_users: reply.likes.filter_map { |like|
            next unless like.user && like.user.deleted_at.nil?

            {
              id: like.user.id,
              name: like.user.name,
              username: like.user.username
            }
          },

          retweets_count: reply.retweets.count,

          retweeted: current_user ?
            reply.retweets.exists?(user: current_user) :
            false,

          retweeted_users: reply.retweets.filter_map { |retweet|
            next unless retweet.user && retweet.user.deleted_at.nil?

            {
              id: retweet.user.id,
              name: retweet.user.name,
              username: retweet.user.username
            }
          },

          replies_count: reply.replies.count
        }
      }
    }
  end

  # 投稿作成
  def create
    tweet = current_user.tweets.build(tweet_params)

    if tweet.save
      ActionCable.server.broadcast(
        "timeline",
        {
          type: "new_tweet"
        }
      )

      render json: {
        id: tweet.id,
        body: tweet.body,
        user_id: tweet.user_id,
        created_at: tweet.created_at,
        user: user_json(current_user)
      }, status: :created
    else
      render json: {
        errors: tweet.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  # 返信作成
  def reply
    parent = Tweet.find_by(id: params[:id])

    unless parent
      render json: {
        error: "返信先の投稿が見つかりません"
      }, status: :not_found

      return
    end

    unless parent.user.visible_to?(current_user)
      render json: {
        error: "この投稿に返信する権限がありません"
      }, status: :forbidden

      return
    end

    # 返信を作成
    reply = current_user.tweets.build(tweet_params)

    reply.parent_tweet_id = parent.id

    if reply.save

      # 自分の投稿への返信は通知しない
      if parent.user_id != current_user.id &&
         parent.user.notify_reply

        # 通知をデータベースに保存
        notification = Notification.create!(
          user: parent.user,
          actor: current_user,
          tweet: parent,
          notification_type: "reply"
        )

        # 通知をリアルタイム配信
        ActionCable.server.broadcast(
          "notifications_#{parent.user_id}",
          {
            id: notification.id,
            notification_type: "reply",
            message: "#{current_user.name}さんがあなたの投稿に返信しました",
            actor: {
              id: current_user.id,
              name: current_user.name
            },
            tweet_id: parent.id,
            reply_id: reply.id,
            created_at: notification.created_at
          }
        )
      end

      render json: {
        id: reply.id,
        body: reply.body,
        created_at: reply.created_at,

        user: user_json(reply.user),

        likes_count: 0,
        liked: false,
        retweets_count: 0,
        retweeted: false,
        replies_count: 0
      }, status: :created

    else
      render json: {
        errors: reply.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  # 投稿削除
  def destroy
    tweet = Tweet.find_by(id: params[:id])

    unless tweet
      render json: {
        error: "ツイートが存在しません"
      }, status: :not_found

      return
    end

    unless tweet.user_id == current_user.id
      render json: {
        error: "削除権限がありません"
      }, status: :forbidden

      return
    end

    tweet.destroy

    render json: {
      message: "ツイートを削除しました"
    }
  end

  private

  # ユーザー情報を共通形式で返す
  def user_json(user)
    {
      id: user.id,
      name: user.name,
      username: user.username,

      # プロフィール画像が設定されている場合はURLを返す
      icon_image_url: user.icon_image.attached? ?
        rails_blob_url(user.icon_image, host: request.base_url) :
        nil
    }
  end

  def tweet_params
    params.require(:tweet).permit(:body)
  end
end
