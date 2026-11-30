
class ContactInquiriesController < ApplicationController
  before_action :authenticate_user!

  # お問い合わせを作成
  def create
    inquiry = current_user.contact_inquiries.new(inquiry_params)

    if inquiry.save

      # 運営側へお問い合わせメールを送信
      begin
        ContactInquiryMailer.notify_admin(inquiry).deliver_now
      rescue StandardError => e
        Rails.logger.error("お問い合わせメール送信失敗: #{e.message}")
      end

      render json: {
        message: "お問い合わせを受け付けました。"
      }, status: :created

    else
      render json: {
        errors: inquiry.errors.full_messages
      }, status: :unprocessable_entity
    end
  end

  private

  # 受け付けるパラメータを制限
  def inquiry_params
    params.require(:inquiry).permit(
      :category,
      :email,
      :subject,
      :message
    )
  end
end
