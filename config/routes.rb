Rails.application.routes.draw do
  resources :magic_links, only: %i[ new create show ], param: :token
  resource :session, only: %i[ create destroy ]

  resources :accounts, only: %i[ new create ]
  scope "accounts/:account_id", module: :accounts, as: :account do
    root "dashboards#show"
  end

  get "up" => "rails/health#show", as: :rails_health_check
  root "home#index"
end
