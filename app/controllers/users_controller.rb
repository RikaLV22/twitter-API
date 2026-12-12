
class UsersController < ApplicationController
  before_action :set_user, only: [ :show, :update, :destroy ]

  before_action :authenticate_user!, only: [
    :show,
    :update,
    :destroy,
    :me,
    :change_password,
    :delete_account,
    :notification_settings,
    :update_notification_settings,
    :privacy_settings,
    :update_privacy_settings,
    :followers,
    :following
  ]

  before_action :correct_user!, only: [ :update, :destroy ]

  # ========================================
  # ユーザー一覧
  # ========================================
  def index
    users = User.active_users

    visible_users = users.filter_map do |user|
      next unless user.visible_to?(current_user)

      {
        id: user.id,
        name: user.name,
        username: user.username,
        profile: user.profile,
        private_account: user.private_account
      }
    end

    render json: visible_users
  end

  # ========================================
  # ユーザー詳細
  # ========================================
  def show
    follow = current_user.active_follows.find_by(
      followed_id: @user.id
    )

    can_view_posts = @user.visible_to?(current_user)

    render json: {
      id: @user.id,
      name: @user.name,
      username: @user.username,
      profile: @user.profile,
      private_account: @user.private_account,
      enrollment_year: @user.enrollment_year,
      grade: @user.current_grade,

      icon_image_url: @user.icon_image.attached? ? url_for(@user.icon_image) : nil,
      header_image_url: @user.header_image.attached? ? url_for(@user.header_image) : nil,

      can_view_posts: can_view_posts,

      # 退会済みユーザーを除外した件数
      followers_count: active_followers_count(@user),
      following_count: active_following_count(@user),

      is_following: follow&.accepted? || false,
      follow_status: follow&.status
    }
  end

  # ========================================
  # 自分のプロフィール
  # ========================================
  def me
    render json: {
      id: current_user.id,
      name: current_user.name,
      username: current_user.username,
      profile: current_user.profile,
      enrollment_year: current_user.enrollment_year,
      grade: current_user.current_grade,

      icon_image_url: current_user.icon_image.attached? ? url_for(current_user.icon_image) : nil,
      header_image_url: current_user.header_image.attached? ? url_for(current_user.header_image) : nil,

      # 退会済みユーザーを除外した件数
      followers_count: active_followers_count(current_user),
      following_count: active_following_count(current_user)
    }
  end

  # ========================================
  # 通知設定の取得
  # ========================================
  def notification_settings
    render json: {
      notify_like: current_user.notify_like,
      notify_repost: current_user.notify_repost,
      notify_reply: current_user.notify_reply,
      notify_follow: current_user.notify_follow
    }
  end

  # ========================================
  # 通知設定の更新
  # ========================================
  def update_notification_settings
    if current_user.update(notification_settings_params)
      render json: {
        message: "通知設定を更新しました",
        notification_settings: {
          notify_like: current_user.notify_like,
          notify_repost: current_user.notify_repost,
          notify_reply: current_user.notify_reply,
          notify_follow: current_user.notify_follow
        }
      }, status: :ok
    else
      render json: {
        errors: current_user.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  # ========================================
  # ユーザー登録
  # ========================================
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

  # ========================================
  # 新規登録時のメール認証
  # ========================================
  def confirm
    user = User.active_users.find_by(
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

    if user.verification_token_expires_at.nil? ||
       user.verification_token_expires_at < Time.current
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

  # ========================================
  # プライバシー設定の取得
  # ========================================
  def privacy_settings
    render json: {
      private_account: current_user.private_account
    }
  end

  # ========================================
  # プライバシー設定の更新
  # ========================================
  def update_privacy_settings
    if current_user.update(privacy_settings_params)
      render json: {
        message: "プライバシー設定を更新しました",
        privacy_settings: {
          private_account: current_user.private_account
        }
      }, status: :ok
    else
      render json: {
        errors: current_user.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  # ========================================
  # ユーザー情報の更新
  # ========================================
  def update
    if @user.update(update_params)
      render json: {
        message: "ユーザー情報を更新しました",
        user: {
          id: @user.id,
          name: @user.name,
          username: @user.username,
          profile: @user.profile,
          enrollment_year: @user.enrollment_year,
          grade: @user.current_grade,

          icon_image_url: @user.icon_image.attached? ? url_for(@user.icon_image) : nil,
          header_image_url: @user.header_image.attached? ? url_for(@user.header_image) : nil
        }
      }, status: :ok
    else
      render json: {
        errors: @user.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  # ========================================
  # パスワード変更
  # ========================================
  def change_password
    password_params = params.require(:user).permit(
      :current_password,
      :new_password,
      :new_password_confirmation
    )

    current_password = password_params[:current_password].to_s
    new_password = password_params[:new_password].to_s
    new_password_confirmation = password_params[:new_password_confirmation].to_s

    unless current_user.authenticate(current_password)
      render json: {
        error: "現在のパスワードが正しくありません"
      }, status: :unauthorized
      return
    end

    if new_password.blank?
      render json: {
        error: "新しいパスワードを入力してください"
      }, status: :unprocessable_entity
      return
    end

    unless new_password == new_password_confirmation
      render json: {
        error: "新しいパスワードが一致しません"
      }, status: :unprocessable_entity
      return
    end

    if current_user.update(
      password: new_password,
      password_confirmation: new_password_confirmation
    )
      render json: {
        message: "パスワードを変更しました"
      }, status: :ok
    else
      render json: {
        errors: current_user.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  # ========================================
  # アカウント削除
  # ========================================
  def delete_account
    account_params = params.require(:user).permit(
      :current_password,
      :confirmation
    )

    current_password = account_params[:current_password].to_s
    confirmation = account_params[:confirmation].to_s

    unless current_user.authenticate(current_password)
      render json: {
        error: "現在のパスワードが正しくありません"
      }, status: :unauthorized
      return
    end

    unless confirmation == "退会する"
      render json: {
        error: "確認文字列が正しくありません"
      }, status: :unprocessable_entity
      return
    end

    if current_user.update(deleted_at: Time.current)
      render json: {
        message: "アカウントを削除しました"
      }, status: :ok
    else
      render json: {
        errors: current_user.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  # ========================================
  # ユーザー削除
  # ========================================
  def destroy
    if @user.update(deleted_at: Time.current)
      render json: {
        message: "アカウントを削除しました"
      }, status: :ok
    else
      render json: {
        errors: @user.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  # ========================================
  # フォロワー一覧
  # ========================================
  def followers
    user = User.active_users.find_by(id: params[:user_id])

    unless user
      render json: {
        error: "ユーザーが見つかりません"
      }, status: :not_found
      return
    end

    unless user.visible_to?(current_user)
      render json: {
        error: "このフォロワー一覧を閲覧する権限がありません"
      }, status: :forbidden
      return
    end

    followers = user.passive_follows
                    .accepted
                    .joins(:follower)
                    .merge(User.active_users)
                    .includes(:follower)

    visible_followers = followers.map do |follow|
      follower = follow.follower

      {
        id: follower.id,
        name: follower.name,
        username: follower.username
      }
    end

    render json: visible_followers
  end

  # ========================================
  # フォロー一覧
  # ========================================
  def following
    user = User.active_users.find_by(id: params[:user_id])

    unless user
      render json: {
        error: "ユーザーが見つかりません"
      }, status: :not_found
      return
    end

    unless user.visible_to?(current_user)
      render json: {
        error: "このフォロー一覧を閲覧する権限がありません"
      }, status: :forbidden
      return
    end

    following = user.active_follows
                    .accepted
                    .joins(:followed)
                    .merge(User.active_users)
                    .includes(:followed)

    visible_following = following.map do |follow|
      followed = follow.followed

      {
        id: followed.id,
        name: followed.name,
        username: followed.username
      }
    end

    render json: visible_following
  end

  private

  # ========================================
  # 退会していないユーザーだけ取得
  # ========================================
  def set_user
    @user = User.active_users.find_by(id: params[:id])

    unless @user
      render json: {
        error: "ユーザーが見つかりません"
      }, status: :not_found
    end
  end

  # ========================================
  # 有効なフォロワー数
  # ========================================
  def active_followers_count(user)
    user.passive_follows
        .accepted
        .joins(:follower)
        .merge(User.active_users)
        .count
  end

  # ========================================
  # 有効なフォロー数
  # ========================================
  def active_following_count(user)
    user.active_follows
        .accepted
        .joins(:followed)
        .merge(User.active_users)
        .count
  end

  # ========================================
  # 新規登録時のパラメータ
  # ========================================
  def user_params
    params.require(:user).permit(
      :name,
      :email,
      :password,
      :password_confirmation,
      :enrollment_year,
      :birthday,
      :profile,
      :icon_image,
      :username
    )
  end

  # ========================================
  # プロフィール更新用
  # ========================================
  def update_params
    params.require(:user).permit(
      :name,
      :profile,
      :icon_image,
      :header_image,
      :username,
      :enrollment_year
    )
  end

  # ========================================
  # 通知設定
  # ========================================
  def notification_settings_params
    params.require(:notification_settings).permit(
      :notify_like,
      :notify_repost,
      :notify_reply,
      :notify_follow
    )
  end

  # ========================================
  # プライバシー設定
  # ========================================
  def privacy_settings_params
    params.require(:privacy_settings).permit(
      :private_account
    )
  end
end
