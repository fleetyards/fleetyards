# frozen_string_literal: true

v1_admin_api_routes = lambda do
  resource :sessions, only: %i[create destroy]

  get "resource-access-catalog", to: "resource_access_catalog#index"

  resources :admin_users, only: %i[index show create update destroy] do
    collection do
      get :me
    end

    member do
      get "api-tokens", to: "api_tokens#index"
    end
  end

  resources :api_tokens, path: "api-tokens", only: %i[index create destroy]

  resources :users, only: %i[index show update destroy] do
    collection do
      get :options
    end

    member do
      get "login-as", to: "users#login_as"
      post "resend-confirmation", to: "users#resend_confirmation"
      post "send-password-reset", to: "users#send_password_reset"
      delete "rsi-verification", to: "users#revoke_rsi_verification"
    end

    resources :fleets, only: %i[index], controller: "user_fleets"

    resources :inventories, only: %i[index show] do
      resources :inventory_items, path: "items", only: %i[index show]
    end
  end

  resources :models, only: %i[index show create update destroy] do
    collection do
      get :options
      get "production-states" => "models#production_states"
      put "reload-matrix" => "models#reload_matrix"
      put "reload-scdata" => "models#reload_scdata"
      put "reload-loaners" => "models#reload_loaners"
      put "reload-paints" => "models#reload_paints"
      put "reload-modules" => "models#reload_modules"
    end

    member do
      put "use-rsi-image" => "models#use_rsi_image"
      put "reload-one" => "models#reload_one"
      put "reload-one-matrix" => "models#reload_one_matrix"
      put "reload-one-scdata" => "models#reload_one_scdata"
      put "reload-one-paints" => "models#reload_one_paints"
      put "reload-one-ship-views" => "models#reload_one_ship_views"
    end
  end

  resources :videos, only: %i[index show create update destroy]
  resources :model_modules, path: "model-modules", only: %i[index show create update destroy] do
    collection do
      put "bulk", to: "model_modules#update_bulk"
      delete "bulk", to: "model_modules#destroy_bulk"
    end
    member do
      put :link
      put :unlink
    end
  end
  resources :model_paints, path: "model-paints", only: %i[index show create update destroy]
  resources :model_upgrades, path: "model-upgrades", only: %i[index show create update destroy] do
    member do
      put :link
      put :unlink
    end
  end
  resources :model_module_packages, path: "model-module-packages", only: %i[index show create update destroy]
  resources :model_positions, path: "model-positions", only: %i[index show create update destroy] do
    collection do
      put :regenerate
    end
  end
  # Read for both halves of the table, write only for the curated one -- the
  # policy decides, not the routes, so a refused write is a 403 rather than a
  # missing action.
  resources :hardpoints, only: %i[index show create update destroy]
  resources :docks, only: %i[index show create update destroy]
  resources :dock_capacities, only: %i[index show create update destroy], path: "dock-capacities"
  resources :dock_additions, only: %i[index show create destroy], path: "dock-additions"
  resources :model_loaners, path: "model-loaners", only: %i[index show create update destroy]
  resources :model_snub_crafts, path: "model-snub-crafts", only: %i[index show create update destroy]
  resources :cargo_holds, path: "cargo-holds", only: %i[index show update]

  resources :manufacturers, only: %i[index show create update destroy] do
    collection do
      get :options
    end
  end

  # Read only, all the way down. Every blueprint fact is replaced by the next
  # load, so there is nothing here a human could own -- the section exists to
  # show what a load produced, not to correct it.
  resources :blueprints, only: %i[index show] do
    get :craftable_type_filters, on: :collection
    get :material_filters, on: :collection
    get :org_filters, on: :collection
  end

  # Read only, like missions: a load replaces every fact.
  resources :locations, only: %i[index show update]
  resources :shops, only: %i[show update]

  # Read only, for the reason blueprints are: every fact is replaced by the
  # next load, so there is nothing here a human could own.
  resources :missions, only: %i[index show], controller: "game_missions" do
    collection do
      get :org_filters
      get :standing_filters
      get :reward_kind_filters
    end
  end

  resources :components, only: %i[index show create update destroy] do
    get :category_filters, on: :collection
    put "sync-views", to: "components#sync_views", on: :member
  end

  resources :equipment, only: %i[index show update destroy] do
    get :type_filters, on: :collection
    get :item_type_filters, on: :collection
    get :weapon_class_filters, on: :collection
    get "slots", to: "equipment#slot_filters", on: :collection
    put "sync-views", to: "equipment#sync_views", on: :member
  end

  resources :commodities, only: %i[index show update destroy] do
    get :type_filters, on: :collection
  end

  # Ships the game files describe that we have no model for. Only listed and
  # decided on -- the rows are written by the sc_data load, never by hand.
  resources :sc_data_unlisted_models, path: "unlisted-models", only: %i[index] do
    collection do
      post "bulk-ignore", to: "sc_data_unlisted_models#ignore_bulk"
      post "bulk-mark-as-paint", to: "sc_data_unlisted_models#mark_as_paint_bulk"
      post "bulk-reset", to: "sc_data_unlisted_models#reset_bulk"
    end
    member do
      post :ignore
      post "create-model", to: "sc_data_unlisted_models#create_model"
      post "mark-as-paint", to: "sc_data_unlisted_models#mark_as_paint"
      post "mark-as-loadout", to: "sc_data_unlisted_models#mark_as_loadout"
      post :link
      post :reset
    end
  end

  resources :fleets, only: %i[index show create update destroy] do
    collection do
      get :options
    end

    member do
      post "rsi-verification", to: "fleets#confirm_rsi_verification"
      delete "rsi-verification", to: "fleets#revoke_rsi_verification"
    end

    resources :fleet_members, path: "members", only: %i[index show update destroy] do
      member do
        get "login-as", to: "fleet_members#login_as"
      end
    end

    resources :fleet_inventories, path: "inventories", only: %i[index show] do
      resources :fleet_inventory_items, path: "items", only: %i[index show]
    end
  end

  resources :fleet_fid_claims, path: "fleet-fid-claims", only: %i[index update] do
    member do
      put :cancel
    end
  end

  resources :destroyed_fleets, path: "destroyed-fleets", only: %i[index] do
    member do
      post :restore
    end
  end

  resources :vehicles, only: %i[index show update destroy]

  resources :item_prices, path: "item-prices", only: %i[index show create update destroy]

  resources :versions, only: %i[index] do
    collection do
      get :recent
    end

    member do
      put "revert" => "versions#revert"
    end
  end

  # `controller:` because a singular resource pluralises to `dashboards#show`.
  resource :dashboard, only: %i[show], controller: "dashboard"

  resource :stats, only: [] do
    get "quick-stats" => "stats#quick_stats"
    get "most-viewed-pages" => "stats#most_viewed_pages"
    get "visits-per-day" => "stats#visits_per_day"
    get "visits-per-month" => "stats#visits_per_month"
    get "registrations-per-month" => "stats#registrations_per_month"
  end

  resources :images, only: %i[index create destroy update] do
    collection do
      put :attach
      put "bulk", to: "images#update_bulk"
    end
  end

  resources :imports, only: %i[index show] do
    member do
      put :cleanup
    end
    collection do
      put "cleanup-bulk", to: "imports#cleanup_bulk"
      put :load, to: "imports#start_load"
    end
  end

  resources :announcements, only: %i[index show create update destroy] do
    member do
      put :publish
      put "send-test", to: "announcements#send_test", as: :send_test
      put "deliveries/:channel/retry", to: "announcements#retry_delivery", as: :retry_delivery
      put "refresh-engagement", to: "announcements#refresh_engagement", as: :refresh_engagement
    end
  end

  resources :funding_goals, path: "funding-goals", only: %i[index show create update destroy]
  resources :game_events, path: "game-events", only: %i[index show create update destroy]
  resources :raffles, only: %i[index show create update destroy] do
    member do
      post :draw
    end
    resources :entries, controller: "raffle_entries", only: %i[index]
  end
  resource :homepage_settings, path: "homepage-settings", only: %i[show update]
  resources :supporter_contributions, path: "supporter-contributions", only: %i[index show create update destroy] do
    collection do
      get :stats
      get "per-month" => "supporter_contributions#per_month"
      get "per-day" => "supporter_contributions#per_day"
      post "sync-patreon" => "supporter_contributions#sync_patreon"
      put "update-bulk", to: "supporter_contributions#update_bulk"
      put "destroy-bulk", to: "supporter_contributions#destroy_bulk"
    end
  end

  resources :fleet_subscriptions, path: "fleet-subscriptions", only: %i[index show create update destroy]

  resources :feedbacks, path: "feedback", only: %i[index show] do
    member do
      put :resolve
      put :reopen
      post :reply, path: "replies"
    end
  end

  resources :oauth_applications, path: "oauth-applications", only: %i[index show create update destroy] do
    collection do
      put "reject-bulk", to: "oauth_applications#reject_bulk"
    end

    member do
      put :approve
      put :reject
    end
  end

  resources :rsi_request_logs, path: "rsi-request-logs", only: %i[index] do
    member do
      put :resolve
    end
  end

  resources :notifications, only: %i[index destroy] do
    member do
      put :read
      put :unread
      put :archive
      put :unarchive
    end
    collection do
      get "unread-count", to: "notifications#unread_count"
      put "read-all", to: "notifications#read_all"
      delete "destroy-all", to: "notifications#destroy_all"
      # PUT rather than DELETE for the destructive one: the selection travels in
      # the body, and a DELETE with a body is refused by enough proxies and
      # clients to not be worth it. `vehicles#destroy_bulk` made the same call.
      put "read-bulk", to: "notifications#read_bulk"
      put "unread-bulk", to: "notifications#unread_bulk"
      put "archive-bulk", to: "notifications#archive_bulk"
      put "unarchive-bulk", to: "notifications#unarchive_bulk"
      put "destroy-bulk", to: "notifications#destroy_bulk"
    end
  end

  # Flag lifecycle belongs to config/feature_flags.yml, so no create/destroy here.
  resources :features, only: %i[index show] do
    member do
      get :history
      put :enable
      put :disable
      put "enable-actor", to: "features#enable_actor"
      put "disable-actor", to: "features#disable_actor"
      put "enable-group", to: "features#enable_group"
      put "disable-group", to: "features#disable_group"
      put "enable-percentage-of-actors", to: "features#enable_percentage_of_actors"
      put "enable-percentage-of-time", to: "features#enable_percentage_of_time"
      put "toggle-user-self-service", to: "features#toggle_user_self_service"
      put "toggle-fleet-self-service", to: "features#toggle_fleet_self_service"
    end
  end
end

scope :v1, as: :v1 do
  scope module: :v1, &v1_admin_api_routes
end
