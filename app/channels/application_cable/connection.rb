
module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      token = request.params[:token]

      decoded = JsonWebToken.decode(token) if token.present?

      user_id = decoded&.[](:user_id)

      self.current_user = User.find_by(id: user_id)

      reject_unauthorized_connection unless current_user
    end
  end
end
