class TweetsController < ApplicationController
  before_action :authenticate_user!, only: [ :create, :destroy ]


  def index
    tweets = Tweet.where(parent_tweet_id: nil)
                  .includes(:user, :likes, :retweets, :replies)
                  .order(created_at: :desc)


    render json: tweets.map { |tweet|
      {
        id: tweet.id,
        body: tweet.body,

        user: {
          id: tweet.user.id,
          name: tweet.user.username,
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


        replies_count: tweet.replies.count
      }
    }
  end



  def show
    tweet = Tweet.includes(
      :user,
      :likes,
      :retweets,
      replies: [
        :user,
        :likes,
        :retweets
      ]

    ).find(params[:id])


    render json: {

      id: tweet.id,
      body: tweet.body,


      user: {
        id: tweet.user.id,
        name: tweet.user.username,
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


          user: {
            id: r.user.id,
            name: r.user.username,
            username: r.user.username
          },


          likes_count: r.likes.count,


          liked: current_user ?
            r.likes.exists?(user: current_user) :
            false,


          retweets_count: r.retweets.count,


          retweeted: current_user ?
            r.retweets.exists?(user: current_user) :
            false,


          replies_count: r.replies.count

        }
      }

    }
  end



  def create
    tweet = current_user.tweets.build(tweet_params)


    if tweet.save

      render json: tweet,
             include: :user,
             status: :created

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

        name: reply.user.username,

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
