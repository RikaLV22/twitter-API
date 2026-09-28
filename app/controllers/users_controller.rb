class UsersController < ApplicationController
  before_action :set_user, only: [ :show, :update, :destroy ]
  before_action :authenticate_user!, only: [ :show, :update, :destroy, :me ]
  before_action :correct_user!, only: [ :update, :destroy ]

  def index
    users = User.where(deleted_at: nil)

    render json: users
  end

  def show
  render json: {
    id: @user.id,
    name: @user.name,
    username: @user.username,
    profile: @user.profile,
    followers_count: @user.followers.count,
    following_count: @user.following.count,
    is_following: current_user ?
      current_user.following.exists?(@user.id) :
      false
  }
  end

  def me
  render json: {
    id: current_user.id,
    name: current_user.name,
    username: current_user.username,
    profile: current_user.profile,
    icon_image_url: current_user.icon_image.attached? ? url_for(current_user.icon_image) : nil,
    followers_count: current_user.followers.count,
    following_count: current_user.following.count
  }
  end

  def create
    user = User.new(user_params)

    if user.save

      UserMailer.confirmation_email(user).deliver_now

      render json: {
        message: "ユーザーの仮登録完了。本登録用確認メールを送信しました。"
      }, status: :created

    else

      render json: {
        errors: user.errors.full_messages
      }, status: :unprocessable_entity

    end
  end

  def confirm
    user = User.find_by(
      verification_token: params[:token]
    )

    if user.nil?
      render json: {
        error: "無効な確認URLです"
      }, status: :not_found

      return
    end

    if user.email_verified?
      render json: {
        message: "すでにメール認証済みです"
      }, status: :ok

      return
    end

    if user.verification_token_expires_at < Time.current
      render json: {
        error: "確認URLの有効期限が切れています"
      }, status: :unprocessable_entity

      return
    end

    user.update!(
      email_verified: true,
      verification_token: nil,
      verification_token_expires_at: nil
    )

    render json: {
      message: "メール認証が完了しました"
    }, status: :ok
  end

  def update
    if @user.update(update_params)
      render json: {
        message: "ユーザー情報を更新しました",
        user: @user
      }
    else
      render json: {
        errors: @user.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  def destroy
    @user.update(deleted_at: Time.current)

    render json: {
      message: "We are currently investigating your account."
    }
  end
  def followers
  user = User.find(params[:user_id])

  render json: user.followers.map { |follower|
    {
      id: follower.id,
      name: follower.name,
      username: follower.username
    }
  }
  end

  def following
    user = User.find(params[:user_id])

    render json: user.following.map { |followed|
      {
        id: followed.id,
        name: followed.name,
        username: followed.username
      }
    }
  end

  private

  def set_user
    @user = User.find(params[:id])
  end

  def user_params
    params.require(:user).permit(
      :name,
      :email,
      :password,
      :password_confirmation,
      :grade,
      :birthday,
      :profile,
      :icon_image,
      :username
    )
  end

  def update_params
    params.require(:user).permit(
      :name,
      :profile,
      :icon_image,
      :username
    )
  end
end
