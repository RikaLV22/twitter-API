class UsersController < ApplicationController
before_action :set_user, only: [ :show, :update, :destroy ]

before_action :authenticate_user!, only: [
  :show,
  :update,
  :destroy,
  :me,
  :request_email_change,
  :change_password,
  :delete_account,
  :notification_settings,
  :update_notification_settings,
  :privacy_settings,
  :update_privacy_settings
]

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

  # 通知設定の取得
  def notification_settings
    render json: {
      notify_like: current_user.notify_like,
      notify_repost: current_user.notify_repost,
      notify_reply: current_user.notify_reply,
      notify_follow: current_user.notify_follow
    }
  end

  # 通知設定の更新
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

  def confirm_email_change
  user = User.find_by(email_change_token: params[:token])

  # トークンが存在しない場合
  if user.nil?
    render json: {
      error: "無効な確認URLです"
    }, status: :not_found
    return
  end

  # トークンの有効期限を確認
  if user.email_change_token_expires_at.nil? ||
     user.email_change_token_expires_at < Time.current
    render json: {
      error: "確認URLの有効期限が切れています"
    }, status: :unprocessable_entity
    return
  end

  # 変更先メールアドレスが存在しない場合
  if user.pending_email.blank?
    render json: {
      error: "変更先メールアドレスが見つかりません"
    }, status: :unprocessable_entity
    return
  end

  # 変更先メールアドレスが他のユーザーに使われていないか再確認
  email_taken = User.where.not(id: user.id)
    .where(
      "LOWER(email) = ? OR LOWER(pending_email) = ?",
      user.pending_email.downcase,
      user.pending_email.downcase
    )
    .exists?

  if email_taken
    render json: {
      error: "このメールアドレスは既に使用されています"
    }, status: :unprocessable_entity
    return
  end

  # メールアドレスを正式に変更
  user.update!(
    email: user.pending_email,
    pending_email: nil,
    email_verified: true,
    email_change_token: nil,
    email_change_token_expires_at: nil
  )

  render json: {
    message: "メールアドレスの変更が完了しました"
  }, status: :ok
  end

# プライバシー設定の取得
def privacy_settings
  render json: {
    private_account: current_user.private_account
  }
end

# プライバシー設定の更新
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


  def update
    if @user.update(update_params)
      render json: {
        message: "ユーザー情報を更新しました",
        user: {
          id: @user.id,
          name: @user.name,
          username: @user.username,
          profile: @user.profile
        }
      }
    else
      render json: {
        errors: @user.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  def request_email_change
    user_params = params.require(:user).permit(:email, :current_password)

new_email = user_params[:email].to_s.strip.downcase
current_password = user_params[:current_password].to_s
  # 現在のパスワードを確認
  unless current_user.authenticate(current_password)
    render json: {
      error: "現在のパスワードが正しくありません"
    }, status: :unauthorized
    return
  end

  # メールアドレスの形式を確認
  unless User::VALID_EMAIL_REGEX.match?(new_email)
    render json: {
      error: "メールアドレスの形式が正しくありません"
    }, status: :unprocessable_entity
    return
  end

  # 現在のメールアドレスと同じ場合
  if new_email == current_user.email
    render json: {
      error: "現在と同じメールアドレスです"
    }, status: :unprocessable_entity
    return
  end

  # 他のユーザーが使用中、または変更申請中でないか確認
  existing_user = User.where.not(id: current_user.id)
    .where("LOWER(email) = ? OR LOWER(pending_email) = ?", new_email, new_email)
    .exists?

  if existing_user
    render json: {
      error: "このメールアドレスは既に使用されています"
    }, status: :unprocessable_entity
    return
  end

  # 変更先メールアドレスと認証トークンを保存
  current_user.update!(
    pending_email: new_email,
    email_change_token: SecureRandom.urlsafe_base64,
    email_change_token_expires_at: 10.minutes.from_now
  )

  # 確認メールを送信
  UserMailer.email_change_confirmation(current_user).deliver_now

  render json: {
    message: "変更確認メールを送信しました"
  }, status: :ok
  end

  def change_password
  # 送信されたパラメータを取得
  password_params = params.require(:user).permit(
    :current_password,
    :new_password,
    :new_password_confirmation
  )

  current_password = password_params[:current_password].to_s
  new_password = password_params[:new_password].to_s
  new_password_confirmation = password_params[:new_password_confirmation].to_s

  # 現在のパスワードを確認
  unless current_user.authenticate(current_password)
    render json: {
      error: "現在のパスワードが正しくありません"
    }, status: :unauthorized
    return
  end

  # 新しいパスワードが入力されているか確認
  if new_password.blank?
    render json: {
      error: "新しいパスワードを入力してください"
    }, status: :unprocessable_entity
    return
  end

  # 新しいパスワードと確認用パスワードが一致するか確認
  unless new_password == new_password_confirmation
    render json: {
      error: "新しいパスワードが一致しません"
    }, status: :unprocessable_entity
    return
  end

  # パスワードを更新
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

  def delete_account
  # 送信されたパラメータを取得
  account_params = params.require(:user).permit(
    :current_password,
    :confirmation
  )

  current_password = account_params[:current_password].to_s
  confirmation = account_params[:confirmation].to_s

  # 現在のパスワードを確認
  unless current_user.authenticate(current_password)
    render json: {
      error: "現在のパスワードが正しくありません"
    }, status: :unauthorized
    return
  end

  # 削除意思を確認
  unless confirmation == "退会する"
    render json: {
      error: "確認文字列が正しくありません"
    }, status: :unprocessable_entity
    return
  end

  # アカウントを論理削除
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

  def notification_settings_params
    params.require(:notification_settings).permit(
      :notify_like,
      :notify_repost,
      :notify_reply,
      :notify_follow
    )
  end

  def privacy_settings_params
    params.require(:privacy_settings).permit(
      :private_account
    )
  end
end
