
class ApplicationController < ActionController::API
  # ログイン中のユーザーを取得
  def current_user
    @current_user ||= begin
      token = request.headers["Authorization"]&.split(" ")&.last

      if token
        decoded = JsonWebToken.decode(token)

        if decoded
          # 退会していないユーザーだけ取得する
          User.active_users.find_by(id: decoded[:user_id])
        end
      end
    end
  end

  # ログイン認証
  def authenticate_user!
    unless current_user
      render json: {
        error: "ログインが必要です"
      }, status: :unauthorized
    end
  end

  # 本人確認
  def correct_user!
    unless @user&.id == current_user&.id
      render json: {
        error: "権限がありません"
      }, status: :forbidden
    end
  end
end
