resources :models, param: :slug, only: %i[index show] do
  collection do
    get :fleetchart
    get "fleetchart-views" => "models#fleetchart_views"
    get "with-docks" => "models#with_docks"
    get :latest
    get :slugs
    get :updated
    get :embed
    get :defenses
    get "salvage-ships" => "models#salvage_ships"
  end
  member do
    get :hardpoints
    get :loadout_slots, path: "loadout-slots"
    get :loadout_preview, path: "loadout-preview"
    get :positions
    get :images
    get :videos
    get :variants
    get :loaners
    get "snub-crafts" => "models#snub_crafts"
    get :salvagers
    get "salvage-targets" => "models#salvage_targets"
    get :modules
    get :module_packages, path: "module-packages"
    get :bodykits
    get :upgrades
    get :paints
    get :sales
    get :price_history, path: "price-history"
    get :wishlist_history, path: "wishlist-history"
    get :changes
    get :store_image, path: "store-image"
    get :fleetchart_image, path: "fleetchart-image"
    get :owners, to: "model_owners#index"
  end
  resources :system_loadouts, path: "system-loadouts", only: %i[index] do
    member do
      get :slots
      get :problems
    end
  end
end

resources :model_paints, path: "model-paints", only: %i[index]

namespace :filters do
  resources :models, only: [:index] do
    collection do
      get :options
      get :classifications
      get "production-states" => "models#production_states"
      get :focus
      get :sizes
      get "dock-sizes" => "models#dock_sizes"
      get "vehicle-sizes" => "models#vehicle_sizes"
      get "cargo-options" => "models#cargo_options"
    end
  end
end
