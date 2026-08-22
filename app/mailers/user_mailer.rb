class UserMailer < ApplicationMailer
  default from: ENV["GMAIL_USERNAME"]

  def confirmation_email(user)
    @user = user

    @url = "http://localhost:5173/confirm?token=#{user.verification_token}"

    mail(
      to: @user.email,
      subject: "AIT SNS アカウント確認"
    )
  end
end
