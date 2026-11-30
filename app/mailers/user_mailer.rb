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

  def email_change_confirmation(user)
    @user = user

    @url = "http://localhost:5173/confirm-email-change?token=#{user.email_change_token}"

    mail(
      to: @user.pending_email,
      subject: "AIT SNS メールアドレス変更確認"
    )
  end
end
