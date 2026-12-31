# frozen_string_literal: true

v1_api_routes = lambda do
  get "version", to: "base#version"
  get "sc-data/version", to: "sc_data#current_version"
  get "sc-data/sources", to: "sc_data#sources"
  get "sc-data/builds", to: "sc_data#builds"
  get "sc-data/compare", to: "sc_data#compare"
  get "sc-data/diff", to: "sc_data#diff_summary"
  get "sc-data/diff/:catalogue", to: "sc_data#diff"
  get "sc-data/patch-summary", to: "sc_data#patch_summary"

  get "features/beta", to: "features#beta"
  resource :features, only: %i[show]

  resources :user_features, path: "user-features", only: %i[index] do
    member do
      put :enable
      put :disable
    end
  end

  resources :oauth_applications, path: "oauth-applications", only: %i[index show create update destroy] do
    member do
      put :regenerate_secret, path: "regenerate-secret"
    end
  end

  resources :markdown_images, path: "markdown-images", only: %i[create show]

  resources :feedbacks, path: "feedback", only: %i[index show create] do
    member do
      post :reply, path: "replies"
    end
  end

  get "catalogue/lookup", to: "catalogue#lookup"
  get "catalogue/search", to: "catalogue#search"
  get "search", to: "search#index"

  resource :sessions, only: %i[create destroy] do
    collection do
      post "confirm-access", to: "sessions#confirm_access"
      post "confirm-access-email", to: "sessions#send_confirm_access_email"
      post "confirm-access-code", to: "sessions#verify_confirm_access_code"
    end
  end

  resource :password, only: [:update] do
    collection do
      post "request", to: "passwords#request_email"
      put ":reset_password_token", to: "passwords#update_with_token"
    end
  end

  delete "omniauth-connections/:provider", to: "omniauth_connections#destroy", as: :omniauth_connection

  draw "api/users_routes"
  draw "api/friendships_routes"
  draw "api/otp_routes"
  draw "api/models_routes"
  draw "api/hangar_routes"
  draw "api/vehicles_routes"
  draw "api/vehicle_loadouts_routes"
  draw "api/vehicle_log_entries_routes"
  draw "api/vehicle_inventories_routes"
  draw "api/fleets_routes"
  draw "api/tours_routes"
  draw "api/squads_routes"
  draw "api/enemies_routes"
  draw "api/beacons_routes"
  draw "api/markers_routes"
  draw "api/payouts_routes"
  draw "api/blueprints_routes"
  draw "api/components_routes"
  draw "api/hardpoints_routes"
  draw "api/cargo_containers_routes"
  draw "api/commodities_routes"
  draw "api/trade_routes_routes"
  draw "api/equipment_routes"
  draw "api/dressing_room_routes"
  draw "api/game_missions_routes"
  draw "api/factions_routes"
  draw "api/ores_routes"
  draw "api/landing_services_routes"

  resources :game_events, path: "game-events", only: %i[index]
  get "homepage", to: "homepage#show"
  draw "api/locations_routes"
  draw "api/shops_routes"
  draw "api/cart_routes"
  draw "api/raffle_routes"
  draw "api/imports_routes"
  draw "api/notifications_routes"
  draw "api/notification_preferences_routes"
  draw "api/push_subscriptions_routes"
  draw "api/saved_filters_routes"

  resources :manufacturers, param: :slug, only: %i[index] do
    get "with-models", to: "manufacturers#with_models", on: :collection
  end

  namespace :filters do
    resources :manufacturers, only: [] do
      collection do
        get :options
      end
    end
  end

  get "supporters", to: "supporters#index"
  get "supporters/progress", to: "supporters#progress"

  post "compare/share", to: "compare#share", as: :compare_share

  resources :images, only: %i[index] do
    get :random, on: :collection
  end

  resources :mission_slots, path: "mission-slots", only: %i[create update destroy] do
    put :sort, on: :collection
  end

  resources :fleet_event_slots, path: "fleet-event-slots", only: %i[create update destroy] do
    put :sort, on: :collection
    member do
      post :signup, to: "fleet_event_signups#create"
      patch :signup, to: "fleet_event_signups#update"
      delete :signup, to: "fleet_event_signups#destroy_self"
    end
  end

  resources :fleet_event_signups, path: "fleet-event-signups", only: %i[destroy] do
    member do
      patch :assign, to: "fleet_event_signups#update_admin"
    end
  end

  namespace :stats do
    get "quick-stats", to: "base#quick_stats"
    get "models-per-month", to: "base#models_per_month"
    get "models-by-size", to: "base#models_by_size"
    get "models-by-production-status", to: "base#models_by_production_status"
    get "models-by-manufacturer", to: "base#models_by_manufacturer"
    get "models-by-classification", to: "base#models_by_classification"
    get "components-by-class", to: "base#components_by_class"
    get "vehicles-by-model", to: "base#vehicles_by_model"
    get "vehicles-per-month", to: "base#vehicles_per_month"
    get "ships-of-the-month", to: "base#ships_of_the_month"
    get "trending-ships", to: "base#trending_ships"
    get "wishlist-by-model", to: "base#wishlist_by_model"
    get "wish-to-own-ratio", to: "base#wish_to_own_ratio"
    get "top-paints", to: "base#top_paints"
    get "pledge-price-changes", to: "base#pledge_price_changes"
    get "ingame-price-changes", to: "base#ingame_price_changes"
    get "most-wishlisted", to: "base#most_wishlisted"
    get "patch-changes", to: "base#patch_changes"
  end
end

scope :v1, as: :v1 do
  scope module: :v1, &v1_api_routes

  root to: "v1/base#root"
end
