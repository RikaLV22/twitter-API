
Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  resources :contact_inquiries, only: [ :create ]

  resources :users, only: [ :index, :show, :create, :update, :destroy ]
  get "/users/:user_id/retweets",
    to: "tweets#retweets"
  resources :tweets, only: [ :index, :show, :create, :destroy ] do
    post :reply, on: :member

    post :like, to: "likes#create"
    delete :like, to: "likes#destroy"

    post :retweet, to: "retweets#create"
    delete :retweet, to: "retweets#destroy"
  end

  resources :users do
    post "follow", to: "follows#create"
    delete "unfollow/:id", to: "follows#destroy"

    get "liked_tweets", to: "tweets#liked_by_user"
    get "followers", to: "users#followers"
    get "following", to: "users#following"
    get "replies", to: "tweets#replies"
    get "retweets", to: "tweets#retweets"
  end

  # フォローリクエスト
  get "/me/follow_requests", to: "follows#requests"
  patch "/me/follow_requests/:id/approve", to: "follows#approve"
  delete "/me/follow_requests/:id/reject", to: "follows#reject"

  # ログイン
  post "/login", to: "auth#login"

  # 新規登録時のメール認証
  get "/confirm", to: "users#confirm"
  post "/users/confirm", to: "users#confirm"

  # 自分のユーザー情報
  get "/me", to: "users#me"

  # 通知設定
  get "/me/notification_settings", to: "users#notification_settings"
  patch "/me/notification_settings", to: "users#update_notification_settings"

  # 通知一覧・既読・削除
  get "/me/notifications", to: "notifications#index"
  patch "/me/notifications/:id/read", to: "notifications#read"
  delete "/me/notifications/:id", to: "notifications#destroy"

  # プライバシー設定
  get "/me/privacy_settings", to: "users#privacy_settings"
  patch "/me/privacy_settings", to: "users#update_privacy_settings"

  # パスワード変更
  post "/me/change_password", to: "users#change_password"

  # アカウント削除
  post "/me/delete_account", to: "users#delete_account"
end
