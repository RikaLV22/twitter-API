
class TweetsController < ApplicationController
  before_action :authenticate_user!, only: [
    :create,
    :destroy,
    :liked_by_user,
    :reply,
    :replies,
    :retweets
  ]

  # ========================================
  # タイムライン
  # ========================================
  def index
    tweets = Tweet.where(parent_tweet_id: nil)
                  .includes(
                    :user,
                    likes: :user,
                    retweets: :user,
                    replies: :user
                  )

    # 学年が指定されている場合は、その学年の投稿だけ取得
    if params[:grade].present?
      grade = begin
        Integer(params[:grade], 10)
      rescue ArgumentError, TypeError
        nil
      end

      if grade.nil? || grade < 1
        render json: {
          error: "学年の指定が正しくありません"
        }, status: :bad_request
        return
      end

      target_enrollment_year =
        User.current_academic_year - grade + 1

      tweets = tweets
        .joins(:user)
        .where(users: {
          enrollment_year: target_enrollment_year
        })
    end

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

          likes_count: active_likes_count(tweet),

          liked: current_user ?
            tweet.likes.exists?(user: current_user) :
            false,

          # 退会していないユーザーのいいね一覧
          liked_users: tweet.likes.filter_map { |like|
            next unless like.user && like.user.deleted_at.nil?

            {
              id: like.user.id,
              name: like.user.name,
              username: like.user.username,
              created_at: like.created_at
            }
          },

          retweets_count: active_retweets_count(tweet),

          retweeted: current_user ?
            tweet.retweets.exists?(user: current_user) :
            false,

          # 退会していないユーザーのリポスト一覧
          retweeted_users: tweet.retweets.filter_map { |retweet|
            next unless retweet.user && retweet.user.deleted_at.nil?

            {
              id: retweet.user.id,
              name: retweet.user.name,
              username: retweet.user.username,
              created_at: retweet.created_at
            }
          },

          replies_count: active_replies_count(tweet)
        },

        retweeted_by: nil,

        timeline_created_at: tweet.created_at
      }

      # リポストもタイムラインに表示する
      tweet.retweets.each do |retweet|
        # リポストしたユーザーが退会済みなら表示しない
        next unless retweet.user && retweet.user.deleted_at.nil?

        timeline_items << {
          timeline_id: "retweet-#{retweet.id}",

          tweet: {
            id: tweet.id,
            body: tweet.body,
            created_at: tweet.created_at,
            user: user_json(tweet.user),

            likes_count: active_likes_count(tweet),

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

            retweets_count: active_retweets_count(tweet),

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

            replies_count: active_replies_count(tweet)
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

  # ========================================
  # ユーザーがいいねした投稿一覧
  # ========================================
  def liked_by_user
    user = User.active_users.find_by(id: params[:user_id])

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

        likes_count: active_likes_count(tweet),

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

        retweets_count: active_retweets_count(tweet),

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

        replies_count: active_replies_count(tweet)
      }
    }
  end

  # ========================================
  # ユーザーの返信一覧
  # ========================================
  def replies
    user = User.active_users.find_by(id: params[:user_id])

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

        likes_count: active_likes_count(tweet),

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

        retweets_count: active_retweets_count(tweet),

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

        replies_count: active_replies_count(tweet)
      }
    }
  end

  # ========================================
  # ユーザーのリポスト一覧
  # ========================================
  def retweets
    user = User.active_users.find_by(id: params[:user_id])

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

        likes_count: active_likes_count(tweet),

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

        retweets_count: active_retweets_count(tweet),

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

        replies_count: active_replies_count(tweet),

        retweeted_at: retweet.created_at
      }
    }
  end

  # ========================================
  # 投稿詳細
  # ========================================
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

    # 退会していないユーザーの返信だけ表示
    visible_replies = tweet.replies.select { |reply|
      reply.user && reply.user.deleted_at.nil?
    }

    render json: {
      id: tweet.id,
      body: tweet.body,
      created_at: tweet.created_at,

      user: user_json(tweet.user),

      likes_count: active_likes_count(tweet),

      liked: current_user ?
        tweet.likes.exists?(user: current_user) :
        false,

      retweets_count: active_retweets_count(tweet),

      retweeted: current_user ?
        tweet.retweets.exists?(user: current_user) :
        false,

      replies_count: active_replies_count(tweet),

      replies: visible_replies.map { |reply|
        {
          id: reply.id,
          body: reply.body,
          created_at: reply.created_at,

          user: user_json(reply.user),

          likes_count: active_likes_count(reply),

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

          retweets_count: active_retweets_count(reply),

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

          replies_count: active_replies_count(reply)
        }
      }
    }
  end

  # ========================================
  # 投稿作成
  # ========================================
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

  # ========================================
  # 返信作成
  # ========================================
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

  # ========================================
  # 投稿削除
  # ========================================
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

  # ========================================
  # 退会していないユーザーのいいね数
  # ========================================
  def active_likes_count(tweet)
    tweet.likes
         .joins(:user)
         .merge(User.active_users)
         .count
  end

  # ========================================
  # 退会していないユーザーのリポスト数
  # ========================================
  def active_retweets_count(tweet)
    tweet.retweets
         .joins(:user)
         .merge(User.active_users)
         .count
  end

  # ========================================
  # 退会していないユーザーの返信数
  # ========================================
  def active_replies_count(tweet)
    tweet.replies
         .joins(:user)
         .merge(User.active_users)
         .count
  end

  # ========================================
  # ユーザー情報を共通形式で返す
  # ========================================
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

  # ========================================
  # 投稿パラメータ
  # ========================================
  def tweet_params
    params.require(:tweet).permit(:body)
  end
end
