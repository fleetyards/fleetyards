resources :fleets, param: :slug, only: %i[show create update destroy] do
  collection do
    post :check
    get :invites
    get :my
    post "use-invite", to: "fleet_invite_urls#use"
    post "find-by-invite/:token", to: "fleets#find_by_invite"
    get "resource-access-catalog", to: "fleet_resource_access_catalog#index"
  end

  get "search", to: "fleet_search#index"

  resources :fleet_vehicles, path: "vehicles", only: %i[index] do
    collection do
      get :export
      get :fleetchart
      get "export/hangar-link", to: "fleet_vehicles#export_hangar_link"
    end
  end

  # Not under members/: there it would shadow a member named "health".
  get "member-health", to: "fleet_member_health#show"

  resources :fleet_members, path: "members", param: :username, only: %i[index show create update destroy] do
    member do
      put :demote
      put :promote
      put :accept, to: "fleet_members#accept_request"
      put :decline, to: "fleet_members#decline_request"
      post "verification-reminder", to: "fleet_members#remind_verification"
    end

    resources :fleet_membership_awards, path: "awards", only: %i[index create destroy]
  end

  resource :fleet_membership, path: "membership", only: %i[show update destroy] do
    put :accept, to: "fleet_memberships#accept_invitation"
    put :decline, to: "fleet_memberships#decline_invitation"
    put :withdraw, to: "fleet_memberships#withdraw_request"
  end

  resources :fleet_invite_urls, path: "invite-urls", param: :token, only: %i[index create destroy]

  resources :fleet_squadrons, path: "squadrons", param: :slug, only: %i[index show create update destroy] do
    member do
      put :move
      post :join
      delete :leave
    end

    resources :fleet_squadron_members, path: "members", param: :username, only: %i[index create update destroy]

    resources :fleet_squadron_requests, path: "requests", param: :username, only: %i[index create destroy] do
      put :accept, on: :member
    end

    resource :fleet_squadron_ship_selection, path: "my-ships", only: %i[show update]

    resources :fleet_squadron_ship_requests, path: "ship-requests", only: %i[index create destroy] do
      put :accept, on: :member
    end

    resources :fleet_squadron_flights, path: "flights", only: %i[index show create update destroy] do
      put :sort, on: :collection

      resources :fleet_squadron_flight_ships, path: "ships", only: %i[create update destroy] do
        put :sort, on: :collection
      end

      resources :fleet_squadron_flight_slots, path: "slots", only: %i[create update destroy] do
        put :sort, on: :collection
        put :candidates, on: :member
      end
    end
  end

  resources :fleet_squadron_roles, path: "squadron-roles", only: %i[index update]

  resources :fleet_task_forces, path: "task-forces", param: :slug, only: %i[index show create update destroy] do
    put :move, on: :member

    resources :fleet_task_force_vehicles, path: "vehicles", only: %i[create update destroy] do
      put :accept, on: :member
    end

    resources :fleet_task_force_ships, path: "ships", only: %i[update] do
      put :sort, on: :collection
    end

    resources :fleet_task_force_slots, path: "slots", only: %i[create update destroy] do
      put :sort, on: :collection
      put :candidates, on: :member
    end
  end

  resources :fleet_roles, path: "roles", only: %i[index update]

  # Addressed by the other fleet's slug, the same way a friendship is addressed
  # by the other user's username.
  resources :fleet_alliances, path: "allies", param: :ally_slug, only: %i[index show create destroy] do
    member do
      put :accept
      put :decline
      put :ignore
    end
  end

  resources :fleet_features, path: "features", only: %i[index] do
    member do
      put :enable
      put :disable
    end
  end

  resource :fleet_rsi_verification, path: "rsi-verification", only: %i[show create destroy] do
    post :check
  end

  resource :fleet_fid_claim, path: "fid-claim", only: %i[show create destroy]

  resource :fleet_notification_setting, path: "notifications", only: %i[show update] do
    get "discord-status", action: :discord_status
  end

  resources :fleet_discord_channels, path: "discord-channels", only: %i[index]
  resources :fleet_discord_roles, path: "discord-roles", only: %i[index]
  resource :fleet_discord_role_mappings, path: "discord-role-mappings", only: %i[show update]

  resources :fleet_inventory_transfers, path: "inventory-transfers",
    controller: "fleet_inventory_transfers", only: %i[index show create] do
    member do
      put :accept
      put :decline
      put :cancel
      post :report
    end
  end

  # What the fleet can craft between them. A join over the members' own
  # markers rather than a resource the fleet owns, so there is nothing here to
  # create or destroy.
  get "blueprints", to: "fleet_blueprints#index"
  get "blueprints/wanted", to: "fleet_blueprints#wanted"

  get "inventory-items", to: "fleet_all_inventory_items#index"
  get "inventory-stock", to: "fleet_all_inventory_stock#index"

  resources :fleet_inventories, path: "inventories", param: :slug, only: %i[index show create update destroy] do
    resources :fleet_inventory_items, path: "items", only: %i[index create update destroy] do
      post :import, on: :collection
    end
    get "stock", to: "fleet_inventory_stock#index"
    put "stock-layout", to: "fleet_inventory_stock#layout"
    get "stock/:slug", to: "fleet_inventory_stock#show", as: "stock_item"
    patch "stock/:slug", to: "fleet_inventory_stock#update"
    delete "stock/:slug", to: "fleet_inventory_stock#destroy"
    post "stock/:slug/handover", to: "fleet_inventory_stock#handover", as: "stock_item_handover"
  end

  resources :fleet_shopping_lists, path: "shopping-lists", only: %i[index show create update destroy] do
    post :copy, on: :member
  end

  get "contract-destinations", to: "fleet_contract_destinations#index"

  resources :fleet_contracts, path: "contracts", param: :slug, only: %i[index show create update destroy] do
    member do
      put :publish
      put :claim
      put :release
      put :fulfil
      put :cancel
      get :progress
    end

    get "payouts", to: "payout_ledgers#show_for_subject"
    post "payouts", to: "payout_ledgers#create"

    resources :fleet_contract_items, path: "items", only: %i[create update destroy]

    resources :fleet_contract_assignments, path: "crew", only: %i[index create destroy] do
      member do
        put :accept
        put :decline
      end
    end
  end

  resources :missions, param: :slug, only: %i[index show create update destroy] do
    put :unarchive, on: :member
    put :publish, on: :member
    resources :mission_teams, path: "teams", only: %i[create update destroy] do
      put :sort, on: :collection
      resources :mission_ships, path: "ships", only: %i[create update destroy] do
        put :sort, on: :collection
        post :duplicate, on: :member
      end
    end
    resources :fleet_events, path: "events", only: %i[create]
  end

  get "calendar", to: "fleet_calendars#show"
  get "activity", to: "fleet_activities#index"
  get "online-members", to: "fleet_online_members#index"
  resources :fleet_announcements, path: "announcements", only: %i[index create update destroy]
  resources :fleet_awards, path: "awards", only: %i[index create update destroy] do
    put :move, on: :member
    get :catalogue, on: :collection
    post :adopt, on: :collection
  end
  resources :fleet_award_tracks, path: "award-tracks", only: %i[index create update destroy] do
    put :move, on: :member
  end
  resources :fleet_handbook_pages, path: "handbook", only: %i[index show create update destroy] do
    put :move, on: :member
  end
  get "events.ics", to: "fleet_calendars#ics", as: :calendar_feed, defaults: {format: "ics"}, constraints: {format: "ics"}

  resource :calendar_subscription, path: "calendar/subscription", only: %i[show create destroy] do
    post :rotate
  end

  resources :fleet_events, path: "events", param: :slug, only: %i[index show create update destroy], constraints: {slug: %r{[^/.]+}} do
    member do
      put :publish
      put "lock-signups", action: :lock_signups
      put "unlock-signups", action: :unlock_signups
      put :start
      put :complete
      put :cancel
      put :unarchive
      post "sync-to-discord", action: :sync_to_discord
      post "skip-occurrence", action: :skip_occurrence
      post "unskip-occurrence", action: :unskip_occurrence
      post "end-series", action: :end_series
      post "split-series", action: :split_series
      patch "update-occurrence", action: :update_occurrence
      post :signup, to: "fleet_event_signups#event_signup"
      get "event.ics", action: :ics, defaults: {format: "ics"}, constraints: {format: "ics"}
    end

    resources :fleet_event_admins, path: "admins", only: %i[index create destroy]

    get "payouts", to: "payout_ledgers#show_for_subject"
    post "payouts", to: "payout_ledgers#create"

    resources :fleet_event_teams, path: "teams", only: %i[create update destroy] do
      put :sort, on: :collection
      resources :fleet_event_ships, path: "ships", only: %i[create update destroy] do
        put :sort, on: :collection
        post "expand-from-model", action: :expand_from_model, on: :member
      end
    end
  end

  # Only the endpoints that need the fleet to resolve them. Everything else a
  # tour does -- settling, cancelling, rotating the invite -- stays addressed
  # by the tour's own slug under /tours: the slug is unique site-wide, and
  # TourPolicy reads the tour's fleet to decide who may do it.
  resources :tours, param: :slug, only: %i[index show create], constraints: {slug: %r{[^/.]+}}

  resource :fleet_stats, path: "stats", only: %i[] do
    get "model-counts", to: "fleet_stats#model_counts"
    get "vehicles", to: "fleet_stats#vehicles"
    get "members", to: "fleet_stats#members"
    get "vehicles-by-model", to: "fleet_stats#vehicles_by_model"
    get "models-by-size", to: "fleet_stats#models_by_size"
    get "models-by-production-status", to: "fleet_stats#models_by_production_status"
    get "models-by-manufacturer", to: "fleet_stats#models_by_manufacturer"
    get "models-by-classification", to: "fleet_stats#models_by_classification"
  end
end

namespace :public do
  resources :fleets, param: :slug, only: %i[index show] do
    resources :fleet_vehicles, path: "vehicles", only: %i[index] do
      get :embed, on: :collection
    end

    resources :fleet_members, path: "members", only: %i[index]

    resources :fleet_squadrons, path: "squadrons", param: :slug, only: %i[index show]

    resources :fleet_awards, path: "awards", only: %i[index]

    resource :fleet_stats, path: "stats", only: %i[] do
      get "vehicles", to: "fleet_stats#vehicles"
      get "model-counts", to: "fleet_stats#model_counts"
      get "members", to: "fleet_stats#members"
      get "vehicles-by-model", to: "fleet_stats#vehicles_by_model"
      get "models-by-size", to: "fleet_stats#models_by_size"
      get "models-by-production-status", to: "fleet_stats#models_by_production_status"
      get "models-by-manufacturer", to: "fleet_stats#models_by_manufacturer"
      get "models-by-classification", to: "fleet_stats#models_by_classification"
    end
  end
end
