class User < ApplicationRecord
    has_secure_password
    has_one_attached :icon_image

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
        format: { with: /\A\/[a-zA-Z0-9_]+\z/ }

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
