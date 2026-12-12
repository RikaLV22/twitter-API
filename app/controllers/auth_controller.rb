
class AuthController < ApplicationController
  # ログイン
  def login
    # 退会していないユーザーだけ検索する
    user = User.active_users.find_by(email: params[:email])

    if user&.authenticate(params[:password])

      # メール認証の確認
      unless user.email_verified?
        render json: {
          error: "メールアドレスの認証が完了していません"
        }, status: :unauthorized
        return
      end

      # JWT発行
      token = JsonWebToken.encode(user_id: user.id)

      render json: {
        token: token,
        user: {
          id: user.id,
          name: user.name,
          email: user.email,
          username: user.username
        }
      }, status: :ok

    else
      render json: {
        error: "メールアドレスまたはパスワードが正しくありません"
      }, status: :unauthorized
    end
  end
end
