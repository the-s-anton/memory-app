Rails.application.routes.draw do
  # The sign-in token travels as a query parameter so filter_parameters masks it in logs.
  resource :magic_link, only: :show
  resource :session, only: %i[ create destroy ]

  resources :accounts, only: %i[ new create ]
  scope "accounts/:account_id", as: :account do
    root "memories#index"
    resource :memory_index, path: "index", only: :show, controller: "memory_indexes"

    resources :memories, except: %i[ index destroy ] do
      scope module: :memories do
        resources :restorations, only: :create
        resources :versions, only: %i[ index show ]
      end
    end
  end

  resources :magic_links, only: %i[ new create ]

  get "up" => "rails/health#show", as: :rails_health_check
  root "home#index"
end
