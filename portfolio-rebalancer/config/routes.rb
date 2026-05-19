Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    namespace :v1 do
      post   "/auth/register", to: "auth#register"
      post   "/auth/login",    to: "auth#login"
      delete "/auth/logout",   to: "auth#logout"

      resources :portfolios do
        member do
          post :rebalance
          get  :summary
        end
        resources :holdings, shallow: true
        resources :rebalancing_suggestions, only: [:index, :show, :update], shallow: true
        resources :tax_events, only: [:index], shallow: true
      end

      resources :price_histories, only: [:index, :show]
      post "/price_histories/refresh", to: "price_histories#refresh"
    end
  end

  require "sidekiq/web"
  mount Sidekiq::Web => "/sidekiq"
end
