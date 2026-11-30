class ContactInquiryMailer < ApplicationMailer
  def notify_admin(inquiry)
    @inquiry = inquiry

    mail(
      to: ENV.fetch("CONTACT_INQUIRY_EMAIL"),
      reply_to: inquiry.email,
      subject: "【AIT COMMUNITY】新しいお問い合わせ"
    )
  end
end
