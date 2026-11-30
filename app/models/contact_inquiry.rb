
class ContactInquiry < ApplicationRecord
  # 送信者との関連付け
  belongs_to :user

  # お問い合わせ種別
  CATEGORIES = [
    "不具合・エラー",
    "アカウントについて",
    "機能・操作について",
    "機能の要望",
    "その他"
  ].freeze

  # 入力チェック
  validates :category,
            presence: true,
            inclusion: { in: CATEGORIES }

  validates :email,
            presence: true,
            length: { maximum: 254 },
            format: { with: URI::MailTo::EMAIL_REGEXP }

  validates :subject,
            presence: true,
            length: { maximum: 100 }

  validates :message,
            presence: true,
            length: { maximum: 3000 }
end
