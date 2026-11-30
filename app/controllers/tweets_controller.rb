class TweetsController < ApplicationController
  before_action :authenticate_user!, only: [ :create, :destroy, :liked_by_user ]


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
      timeline_items << {
        timeline_id: "tweet-#{tweet.id}",

        tweet: {
          id: tweet.id,
          body: tweet.body,
          created_at: tweet.created_at,

          user: {
            id: tweet.user.id,
            name: tweet.user.name,
            username: tweet.user.username
          },

          likes_count: tweet.likes.count,

          liked: current_user ?
            tweet.likes.exists?(user: current_user) :
            false,

          liked_users: tweet.likes.map { |like|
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

          retweeted_users: tweet.retweets.map { |retweet|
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

      tweet.retweets.each do |retweet|
        timeline_items << {
          timeline_id: "retweet-#{retweet.id}",

          tweet: {
            id: tweet.id,
            body: tweet.body,
            created_at: tweet.created_at,

            user: {
              id: tweet.user.id,
              name: tweet.user.name,
              username: tweet.user.username
            },

            likes_count: tweet.likes.count,

            liked: current_user ?
              tweet.likes.exists?(user: current_user) :
              false,

            liked_users: tweet.likes.map { |like|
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

            retweeted_users: tweet.retweets.map { |r|
              {
                id: r.user.id,
                name: r.user.name,
                username: r.user.username,
                created_at: r.created_at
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
  def liked_by_user
  user = User.find(params[:user_id])

  tweets = Tweet.joins(:likes)
                .where(likes: { user_id: user.id })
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

      user: {
        id: tweet.user.id,
        name: tweet.user.name,
        username: tweet.user.username
      },

      likes_count: tweet.likes.count,

      liked: current_user ?
        tweet.likes.exists?(user: current_user) :
        false,

      liked_users: tweet.likes.map { |like|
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

      retweeted_users: tweet.retweets.map { |retweet|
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


    render json: {

      id: tweet.id,
      body: tweet.body,


      user: {
        id: tweet.user.id,
        name: tweet.user.name,
        username: tweet.user.username
      },


      likes_count: tweet.likes.count,

      liked: current_user ?
        tweet.likes.exists?(user: current_user) :
        false,


      retweets_count: tweet.retweets.count,

      retweeted: current_user ?
        tweet.retweets.exists?(user: current_user) :
        false,


      replies_count: tweet.replies.count,


      replies: tweet.replies.map { |r|
        {

          id: r.id,
          body: r.body,
          created_at: r.created_at,


          user: {
            id: r.user.id,
            name: r.user.name,
            username: r.user.username
          },


          likes_count: r.likes.count,


          liked: current_user ?
            r.likes.exists?(user: current_user) :
            false,

          liked_users: r.likes.map { |like|
            {
              id: like.user.id,
              name: like.user.name,
              username: like.user.username
            }
          },


          retweets_count: r.retweets.count,


          retweeted: current_user ?
            r.retweets.exists?(user: current_user) :
            false,

          retweeted_users: r.retweets.map { |retweet|
            {
              id: retweet.user.id,
              name: retweet.user.name,
              username: retweet.user.username
            }
          },


          replies_count: r.replies.count

        }
      }

    }
  end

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
      user: {
        id: current_user.id,
        name: current_user.name,
        username: current_user.username
      }
    }, status: :created
    else

      render json: {
        errors: tweet.errors.full_messages
      },
      status: :unprocessable_entity

    end
  end


  def reply
    parent = Tweet.find(params[:id])


    reply = current_user.tweets.create!(

      body: params.require(:tweet)[:body],

      parent_tweet_id: parent.id

    )


    render json: {

      id: reply.id,

      body: reply.body,


      user: {

        id: reply.user.id,

        name: reply.user.name,

        username: reply.user.username

      },


      likes_count: 0,

      liked: false,

      retweets_count: 0,

      retweeted: false,

      replies_count: 0

    }
  end



  def destroy
  tweet = Tweet.find_by(id: params[:id])


  unless tweet
    render json: {
      error: "ツイートが存在しません"
    },
    status: :not_found

    return
  end


  unless tweet.user_id == current_user.id

    render json: {
      error: "削除権限がありません"
    },
    status: :forbidden

    return
  end


  tweet.destroy


  render json: {
    message: "ツイートを削除しました"
  }
  end



  private


  def tweet_params
    params.require(:tweet).permit(:body)
  end
end
