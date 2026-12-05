
class FollowsController < ApplicationController
  before_action :authenticate_user!

  # フォローまたはフォロー申請
  def create
    user = User.find(params[:user_id])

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

      # フォローまたはフォロー申請の通知
      if status == "pending"
        create_follow_notification(
          recipient: user,
          notification_actor: current_user,
          notification_type: "follow_request",
          message: "#{current_user.name}さんからフォロー申請が届きました"
        )
      else
        create_follow_notification(
          recipient: user,
          notification_actor: current_user,
          notification_type: "follow",
          message: "#{current_user.name}さんにフォローされました"
        )
      end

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

    # 申請したユーザーを取得
    follower = request.follower

    request.update!(status: "accepted")

    # 申請したユーザーに承認通知を送る
    create_follow_notification(
      recipient: follower,
      notification_actor: current_user,
      notification_type: "follow_accepted",
      message: "#{current_user.name}さんがフォロー申請を承認しました"
    )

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

  private

  # フォロー関連の通知を作成・配信
  def create_follow_notification(
    recipient:,
    notification_actor:,
    notification_type:,
    message:
  )
    # 自分自身への通知は作成しない
    return if recipient.id == notification_actor.id

    # 通知設定がOFFなら何もしない
    return unless recipient.notify_follow

    # 通知をデータベースに保存
    notification = Notification.create!(
      user: recipient,
      actor: notification_actor,
      notification_type: notification_type
    )

    # Action Cableでリアルタイム配信
    ActionCable.server.broadcast(
      "notifications_#{recipient.id}",
      {
        id: notification.id,
        notification_type: notification.notification_type,
        message: message,
        actor: {
          id: notification_actor.id,
          name: notification_actor.name
        },
        created_at: notification.created_at
      }
    )
  end
end
