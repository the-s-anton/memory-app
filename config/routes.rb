Rails.application.routes.draw do
  # The public site (SITE_HOST) serves the marketing pages: home, privacy and terms. Any other
  # page there moves to the same path on the app host, where sessions and connectors live, and
  # writes find nothing.
  constraints ->(request) { request.host == Rails.configuration.x.site_host } do
    root "home#index", as: :site_root
    get "privacy", to: "privacy_policies#show"
    get "terms", to: "terms_of_services#show"
    get "*path", format: false, to: redirect(status: 301) { |_params, request|
      ActionDispatch::Http::URL.url_for(
        **Rails.configuration.action_mailer.default_url_options,
        path: request.path, params: request.query_parameters
      )
    }
    match "*path", via: :all, format: false, to: ->(_env) { [ 404, {}, [] ] }
  end

  # Sign in by email: /session/new asks for the address, POST /session emails a one-time link,
  # and /session/magic_link (its token a query parameter logs mask) signs in.
  resource :session, only: %i[ new create destroy ] do
    resource :magic_link, only: %i[ show create ], module: :sessions
  end

  # Opened from the emailed link while signed in; the token travels as a parameter logs mask.
  resource :email_address_verification, only: %i[ show create ]

  resources :accounts, only: %i[ new create ]
  # A person's sign-in addresses, managed in Settings > Profile whichever account it's opened in.
  resources :email_addresses, only: %i[ create destroy ] do
    resource :primacy, only: :create, module: :email_addresses
  end
  # The person-wide MCP server, reaching every account its user belongs to. Each account's own
  # MCP URL below still serves that account alone.
  resource :mcp, only: %i[ show create ], controller: "mcp"
  scope "accounts/:account_id", as: :account do
    root "accounts/overviews#show"
    resource :memory_index, path: "index", only: :show, controller: "memory_indexes"
    # MCP over stateless Streamable HTTP: POST carries JSON-RPC; GET answers 405 (no SSE stream).
    resource :mcp, only: %i[ show create ], controller: "accounts/mcp"

    resources :memberships, only: :destroy, module: :accounts
    resource :departure, only: :create, module: :accounts
    resource :deletion, only: :create, module: :accounts
    resources :invitations, only: %i[ create destroy ], module: :accounts do
      resource :delivery, only: :create, module: :invitations
    end
    resource :download, only: :show, module: :accounts
    # Settings open on the account section; the others sit beside it under /settings.
    resource :settings, only: %i[ show update ], module: :accounts
    resource :purpose, only: :update, module: :accounts
    scope "settings", as: :settings, module: "accounts/settings" do
      resource :members, only: :show
      resource :assistants, only: :show
      resources :connections, only: %i[ update destroy ]
      resource :data, only: :show
      resource :profile, only: :show
    end
    resources :changes, only: :index, module: :accounts
    # Typing-ahead in the search dialog: page titles and words, no model calls.
    resources :suggestions, only: :index, module: :accounts
    resource :analytics, only: :show, module: :accounts

    # Read-only: assistants write memory over MCP; people read it and its history here.
    resources :memories, only: %i[ index show ]
    # Steps every member's assistants follow, apart from memory: assistants load and save them
    # over MCP; people read and remove them here.
    resources :skills, only: %i[ index show destroy ]
  end

  # Like the sign-in link, the invitation token travels as a parameter that logs mask.
  resource :invitation_acceptance, only: %i[ show create ]

  namespace :oauth do
    resources :registrations, only: :create
  end

  use_doorkeeper do
    controllers authorizations: "oauth/authorizations"
    skip_controllers :applications, :authorized_applications, :token_info
  end

  # OAuth discovery (RFC 8414, RFC 9728). Doorkeeper defines no well-known routes of its own.
  scope ".well-known" do
    resource :oauth_authorization_server, path: "oauth-authorization-server", only: :show,
      controller: "oauth/authorization_servers"
    get "oauth-protected-resource/mcp", to: "mcp/protected_resources#show",
      as: :mcp_protected_resource
    get "oauth-protected-resource/accounts/:account_id/mcp",
      to: "accounts/mcp/protected_resources#show", as: :account_mcp_protected_resource
  end

  # The web app manifest (app/views/pwa/manifest.json.erb): name and icons for home screens.
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  resource :privacy_policy, path: "privacy", only: :show
  resource :terms_of_service, path: "terms", only: :show
  # The icon of a site a page cites, fetched and cached by us: readers never ask a third party.
  resources :site_icons, only: :show, param: :name, format: false,
    constraints: { name: /[^\/]+/ }

  # Public Markdown that teaches an assistant to connect and use memory; the Copy prompt links here.
  scope module: :assistants, defaults: { format: :md }, format: false do
    resource :setup, path: "setup.md", only: :show
    resource :guide, path: "guide.md", only: :show
    resource :skills_import, path: "skills.md", only: :show
  end
  # Our Claude Code plugin: the marketplace file Claude Code adds, and the archive it installs.
  scope "claude-code", module: "assistants/claude_code", as: :claude_code, format: false do
    resource :marketplace, path: "marketplace.json", only: :show, defaults: { format: :json }
    resource :plugin, path: "plugin.zip", only: :show
  end

  # Error pages (config.exceptions_app), rendered without the database.
  match ":status", to: "errors#show", via: :all, constraints: { status: /400|404|422|500/ }

  get "up" => "rails/health#show", as: :rails_health_check
  # For an external uptime check: 503 when no job worker has a recent heartbeat.
  scope "up", module: :health, as: :health do
    resource :jobs, only: :show
  end
  root "home#index"
end
