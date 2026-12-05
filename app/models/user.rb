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

    # 指定したユーザーが自分の投稿を閲覧できるか判定
    def visible_to?(viewer)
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

    VALID_EMAIL_REGEX =
        /\At\d{5}tt@aitech\.ac\.jp\z/i


    validates :name, presence: true

    validates :email,
        presence: true,
        uniqueness: true,
        format: {
            with: VALID_EMAIL_REGEX,
            message: "登録できるのは愛知工業大学経営学部経営学科経営情報システム専攻のメールアドレスのみです"
        }

    before_create :generate_verification_token

    validates :username,
    presence: true,
    uniqueness: true,
    format: { with: /\A[a-zA-Z0-9_]+\z/ }

    def generate_verification_token
        self.verification_token = SecureRandom.urlsafe_base64
        self.verification_token_expires_at = 10.minutes.from_now
    end

    scope :active_users, -> { where(deleted_at: nil) }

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
end
