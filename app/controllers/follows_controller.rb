
class FollowsController < ApplicationController
  before_action :authenticate_user!

  # フォローまたはフォロー申請
  def create
    user = User.find(params[:followed_id])

    if user.id == current_user.id
      render json: {
        error: "自分自身はフォローできません"
      }, status: :unprocessable_entity
      return
    end

    existing_follow = current_user.active_follows.find_by(
      followed_id: user.id
    )

    if existing_follow
      render json: {
        error: "すでにフォローまたは申請済みです"
      }, status: :unprocessable_entity
      return
    end

    status = user.private_account ? "pending" : "accepted"

    follow = current_user.active_follows.build(
      followed: user,
      status: status
    )

    if follow.save
      render json: {
        message: status == "pending" ?
          "フォロー申請を送りました" : "フォローしました",
        status: status
      }
    else
      render json: {
        error: "フォローに失敗しました"
      }, status: :unprocessable_entity
    end
  end

  # フォロー解除・申請取り消し
  def destroy
    follow = current_user.active_follows.find_by(
      followed_id: params[:id]
    )

    follow&.destroy

    render json: {
      message: "フォロー解除または申請を取り消しました"
    }
  end

  # 届いたフォロー申請一覧
  def requests
    requests = current_user.passive_follows
                           .pending
                           .includes(:follower)
                           .order(created_at: :desc)

    render json: requests.map { |request|
      {
        id: request.id,
        created_at: request.created_at,
        user: {
          id: request.follower.id,
          name: request.follower.name,
          username: request.follower.username
        }
      }
    }
  end

  # フォロー申請を承認
  def approve
    request = current_user.passive_follows.pending.find_by(
      id: params[:id]
    )

    unless request
      render json: {
        error: "フォロー申請が見つかりません"
      }, status: :not_found
      return
    end

    request.update!(status: "accepted")

    render json: {
      message: "フォロー申請を承認しました"
    }
  end

  # フォロー申請を拒否
  def reject
    request = current_user.passive_follows.pending.find_by(
      id: params[:id]
    )

    unless request
      render json: {
        error: "フォロー申請が見つかりません"
      }, status: :not_found
      return
    end

    request.destroy

    render json: {
      message: "フォロー申請を拒否しました"
    }
  end
end
