
class Follow < ApplicationRecord
  belongs_to :follower, class_name: "User"
  belongs_to :followed, class_name: "User"

  # フォロー状態
  STATUSES = %w[pending accepted].freeze

  validates :follower_id, uniqueness: { scope: :followed_id }

  validates :status, inclusion: { in: STATUSES }

  # 承認済みのフォロー関係
  scope :accepted, -> {
    where(status: "accepted")
  }

  # 承認待ちのフォロー申請
  scope :pending, -> {
    where(status: "pending")
  }

  # 承認済みかどうか
  def accepted?
    status == "accepted"
  end

  # 承認待ちかどうか
  def pending?
    status == "pending"
  end
end
