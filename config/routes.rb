Rails.application.routes.draw do
  devise_for :users

  namespace :admin do
    root "dashboard#show"
    resources :vpn_configs do
      get :download_config, on: :member
      get :qr_code,         on: :member
    end
    resources :vpn_servers, except: :destroy do
      post :sync_configs,     on: :member
      post :refresh_monitoring, on: :member
      post :deploy_script,    on: :member
      post :ping,             on: :member
      get  :status,           on: :member
    end
    resources :vpn_bypass_rules, except: :show
    resources :audit_logs, only: :index
  end

  root "home#index"

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/*
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  # Defines the root path route ("/")
  # root "posts#index"
end
