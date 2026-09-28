class AuthController < ApplicationController
  def login
    user = User.find_by(email: params[:email])

    if user&.authenticate(params[:password])

      unless user.email_verified?
        render json: {
          error: "メールアドレスの認証が完了していません"
        }, status: :unauthorized
        return
      end

      token = JsonWebToken.encode(user_id: user.id)

      render json: {
  token: token,
  user: {
    id: user.id,
    name: user.name,
    email: user.email,
    username: user.username
  }
}
    else
      render json: { error: "ログイン失敗" }, status: :unauthorized
    end
  end
end
