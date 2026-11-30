Rails.application.routes.draw do
  # The sign-in token travels as a query parameter so filter_parameters masks it in logs.
  resource :magic_link, only: :show
  resource :session, only: %i[ create destroy ]

  resources :accounts, only: %i[ new create ]
  scope "accounts/:account_id", module: :accounts, as: :account do
    root "dashboards#show"
  end

  resources :magic_links, only: %i[ new create ]

  get "up" => "rails/health#show", as: :rails_health_check
  root "home#index"
end
