
class User < ApplicationRecord
  has_many :contact_inquiries, dependent: :destroy

  has_secure_password

  has_one_attached :icon_image
  has_one_attached :header_image

  has_many :notifications, dependent: :destroy

  has_many :sent_notifications,
           class_name: "Notification",
           foreign_key: "actor_id",
           dependent: :destroy

  has_many :tweets
  has_many :likes, dependent: :destroy
  has_many :retweets

  has_many :active_follows,
           class_name: "Follow",
           foreign_key: "follower_id",
           dependent: :destroy

  has_many :passive_follows,
           class_name: "Follow",
           foreign_key: "followed_id",
           dependent: :destroy

  has_many :following,
           through: :active_follows,
           source: :followed

  has_many :followers,
           through: :passive_follows,
           source: :follower

  # メールアドレスの形式
  VALID_EMAIL_REGEX =
    /\At\d{5}tt@aitech\.ac\.jp\z/i

  # 名前の入力チェック
  validates :name, presence: true

  # 入学年度の入力チェック
  validates :enrollment_year,
            presence: true,
            on: :create

  validates :enrollment_year,
            numericality: {
              only_integer: true,
              greater_than_or_equal_to: 2000,
              less_than_or_equal_to: ->(_) {
                Date.current.month >= 4 ? Date.current.year : Date.current.year - 1
              }
            },
            allow_nil: true

  # メールアドレスの入力チェック
  # 退会済みユーザーのメールアドレスは再利用可能
  validates :email,
            presence: true,
            uniqueness: {
              conditions: -> { where(deleted_at: nil) }
            },
            format: {
              with: VALID_EMAIL_REGEX,
              message: "登録できるのは愛知工業大学経営学部経営学科経営情報システム専攻のメールアドレスのみです"
            }

  # ユーザー名の入力チェック
  # 退会済みユーザーのユーザー名は再利用可能
  validates :username,
            presence: true,
            uniqueness: {
              conditions: -> { where(deleted_at: nil) }
            },
            format: {
              with: /\A[a-zA-Z0-9_]+\z/
            }

  # メール認証トークンの生成
  before_create :generate_verification_token

  def generate_verification_token
    self.verification_token = SecureRandom.urlsafe_base64
    self.verification_token_expires_at = 10.minutes.from_now
  end

  # 有効なユーザー
  scope :active_users, -> { where(deleted_at: nil) }

  # 公開・非公開アカウントの閲覧権限
  def visible_to?(viewer)
    # 削除済みユーザーは閲覧不可
    return false if deleted_at.present?

    # 公開アカウントなら誰でも閲覧可能
    return true unless private_account?

    # ログインしていない場合は閲覧不可
    return false unless viewer

    # 本人なら閲覧可能
    return true if id == viewer.id

    # 承認済みフォロワーなら閲覧可能
    passive_follows.exists?(
      follower_id: viewer.id,
      status: "accepted"
    )
  end

  # 管理者権限の判定
  def admin?
    admin
  end

  # 現在の大学の年度を取得（4月始まり）
  def self.current_academic_year
    Date.current.month >= 4 ? Date.current.year : Date.current.year - 1
  end

  # 入学年度から現在の学年を計算
  def current_grade
    return nil if enrollment_year.nil?

    self.class.current_academic_year - enrollment_year + 1
  end
end
