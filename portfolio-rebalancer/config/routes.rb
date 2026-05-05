Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      # Auth
      post   "/auth/register", to: "auth#register"
      post   "/auth/login",    to: "auth#login"
      delete "/auth/logout",   to: "auth#logout"

      # Portfolios
      resources :portfolios do
        member do
          post :rebalance
          get  :summary
        end
        resources :holdings, shallow: true
        resources :rebalancing_suggestions, only: [:index, :show, :update], shallow: true
        resources :tax_events, only: [:index], shallow: true
      end

      # Price history — public read
      resources :price_histories, only: [:index, :show]

      # Trigger a price refresh for a symbol (admin / background use)
      post "/price_histories/refresh", to: "price_histories#refresh"
    end
  end

  # Sidekiq Web UI (protect in production)
  require "sidekiq/web"
  mount Sidekiq::Web => "/sidekiq"
end
